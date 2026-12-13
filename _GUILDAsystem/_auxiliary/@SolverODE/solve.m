function [sct_sol, flag, output] = solve(obj, sct_dae, sct_event, rv_x0, sct_options)
% Integrate the network DAE of the data of a run with the given settings.
%
% The data comes from net.build_simulation_data: the blocks (rows in the variable map and
% function handles), the maps, the admittance, the equilibrium (sct_dae), the phases with
% the disturbances as positions (sct_event) and the initial value (rv_x0). solve reads
% only these and the settings sct_options: no network, bus, branch, component,
% controller or scenario. In each phase a tripped unit is masked (its states and inputs
% are left out, a component injects no current, a controller gives no output), an input
% whose source is tripped takes its equilibrium value (build_index), a faulted bus holds
% V = 0, and the admittance matrix is the one of the branch states of the phase
% (sct_dae.c_Y{i_Y}). Called by net.simulate; calling it directly is for advanced use:
%
%   [sct_dae, sct_event, rv_x0] = net.build_simulation_data(tag, time);
%   [sct_sol, flag, output] = net.solver_ODE.solve(sct_dae, sct_event, rv_x0, sct_options);
%
% sct_sol holds the raw trajectories: rv_t (the times; a phase boundary appears twice),
% rm_variable (the variable rows x, Vre, Vim, u, uc of sct_dae.tab_variable; the states and
% inputs of a tripped unit are NaN), rm_I (Ire, Iim of each bus), rm_Icomponent (Ire, Iim of each
% component in the order of sct_dae.c_comp, its f_I at each time; NaN while it is tripped),
% rv_phase (the phase of each time), iv_Y (the position in sct_dae.c_Y of the
% admittance of each time: the branch states it used) and r_tRegularized (the time from
% which the network equations were regularized, NaN when they were algebraic throughout).
% The times are the steps of the solver, or with sct_options.SampleTime > 0 the times
% t0 + k*SampleTime with the start and end of each phase. With SampleTime the solver takes
% the same steps over each phase and the values at those times come from its interpolant
% (solutionFcn); a phase that stops early ends at the time it stopped. solutionFcn calls
% no OutputFcn, so the progress display does not move during a phase (TimeLimit is
% checked by the event function, odeProg.Events). When sct_dae.sct_stop is not empty
% (net.simulate with StopOnOutOfStep or StopOnFrequency; simulateFcn_stop_condition), the
% run stops in a phase when a local angle reaches +-StopAngle (sct_stop.l_angle: the
% internal angle delta of a component that is not tripped minus the angle of its
% terminal bus, or the angle across a branch that joins its buses in the phase, from-end
% minus to-end minus its phase shift; a faulted bus is left out): flag is 2 and
% output.outOfStep holds Time, Unit, Reference and Angle [deg] (empty otherwise); or when
% |omega| of a component that is not tripped reaches StopFrequency (sct_stop.l_freq):
% flag is 4. The angle event is continuous through +-180 deg: for a phasor u = e^(j*Delta)
% (e^(j*delta)*conj(V)/|V| or V1*conj(V2)*e^(-j*phase)/|V1*V2|) it is
% Im(u e^(-jA)) + Re(u e^(-jA)) - 1 = sqrt(2) sin(Delta - A + pi/4) - 1, rising through 0 when
% Delta rises through A, and its mirror for -A; its second zero (Delta = A + 90 deg) is
% rejected by a callback that requires Re(u e^(-jA)) > 0.5.
% sct_options.Regularization ("false", "true" or "auto"; "false" when it is not a field),
% RegularizationTime (eps, 1e-4 s), StopOnVoltageCollapse (true) and StopVoltage (0.02
% pu) choose the form of the network equations (see net.simulate). Regularized, the mass
% matrix has eps on the rows of V and those rows hold j*(sum of I_component - Y*V)
% instead of the current balance (getODEFunction), so that eps*dV/dt = j*dI; with
% StopOnVoltageCollapse the integration stops with flag 3 when the voltage of a bus that
% is not faulted in the phase falls below StopVoltage. "auto" (only with
% StopOnVoltageCollapse; otherwise it is "false") integrates the regularized form only
% after the algebraic one fails, from its last solved point (the start of the phase when
% the phase could not start, except for a phase without differential states), for at most
% max(0.05 s, 50 eps) and 5000 solver steps and not beyond the phase, and warns
% GUILDA:SolverODE:Regularized. That regularized restart judges only the voltage collapse
% (the angle and speed events of sct_stop are left out; with "true" they are watched in
% every phase). Whatever stops it, sct_sol keeps its points up to the stop and
% r_tRegularized is its start; without a crossing the flag is -1 (0 when TimeLimit
% stopped it) and output.message says why it is not a voltage collapse.
% flag is 1 when the simulation reached the end time, 0 when it stopped because the
% run exceeded TimeLimit, and -1 when the solver stopped before the end time or could
% not solve a phase (output.message has the reason; output.exception has the error
% when there was one). In the last two cases sct_sol holds the trajectories up to
% the time reached (output.tEnd), with no time points when the first phase could not
% be solved. An error of other code during a phase, such as a model, stops with an error
% (GUILDA:SolverODE:PhaseFailed, the original as cause).
    arguments (Input)
        obj                       % Solver (net.solver_ODE).
        sct_dae     (1,1) struct  % Blocks, maps, admittance and equilibrium of the network (build_simulation_data).
        sct_event   (:,1) struct  % One element per phase, the disturbances as positions (build_simulation_data).
        rv_x0       (:,1) double  % Initial value of the variable rows of sct_dae.tab_variable.
        sct_options (1,1) struct  % Name-Value options of net.simulate (defaults from GUILDA.setting; Progress as its mode or a ProgressGUILDA to use, PlotFcn checked).
    end
    arguments (Output)
        sct_sol (1,1) struct  % Raw trajectories: rv_t, rm_variable, rm_I, rm_Icomponent, rv_phase, iv_Y, r_tRegularized.
        flag    (1,1) double  % 1 completed, 2 stopped by a local angle (sct_dae.sct_stop), 3 stopped as a voltage collapse (regularized network equations), 4 stopped by a speed deviation (sct_dae.sct_stop), 0 stopped by TimeLimit, -1 stopped by the solver.
        output  (1,1) struct  % Details: message, tEnd, nPhases, nPhasesDone, isSparse (false when the run fell back to dense matrices), exception (MException of a phase that could not be solved, with the original as cause; otherwise empty), outOfStep (Time, Unit, Reference, Angle of the stop; empty struct otherwise).
    end
    ctx = SolverODE.build_index(sct_dae);
    ctx.rv_x0    = ctx.rv_z0;
    ctx.rv_x0(ctx.iv_var) = rv_x0;
    ctx.l_sparse = true;              % until the solver rejects the sparse matrices (see use_dense)
    ctx.c_Y      = sct_dae.c_Y;       % complex, one per set of branch states (c_Y{1}: all closed)
    ctx.i_Y      = 1;                 % matrix of ctx.Ymat (see set_admittance)
    ctx          = SolverODE.set_admittance(ctx, 1, true);

    o = makeODE(sct_options);
    options = odeset("RelTol", o.RelativeTolerance, "AbsTol", o.AbsoluteTolerance);
    np   = numel(sct_event);
    x0   = [];
    Mass = [];

    % Set reporter
    ts = sct_event(1).t1;
    te = sct_event(end).t2;
    odeProg = sct_options.Progress;              % net.simulate gives the one it made before the data of the run
    if ~isa(odeProg, "ProgressGUILDA")      % a mode: a display made here closes at the end or on an error
        odeProg = ProgressGUILDA(odeProg, "Time simulation", [ts,te], sct_options.TimeLimit, Stages="Integration");
        c_prog  = onCleanup(@() delete(odeProg));
        odeProg.set_stage(1);
    end
    o.SolverOptions.OutputFcn = odeProg.OutputFcn;
    ev_prog  = odeEvent("EventFcn", @(t,x) odeProg.Events(t), "Response", "stop");
    o.EventDefinition = ev_prog;
    sct_stop = struct([]);
    if isfield(sct_dae, "sct_stop")
        sct_stop = sct_dae.sct_stop;
    end
    r_sample = NaN;
    if isfield(sct_options, "SampleTime")
        r_sample = sct_options.SampleTime;
    end
    sct_out  = struct([]);       % the stop of StopOnOutOfStep (output.outOfStep)
    sct_frq  = struct([]);       % the stop of StopOnFrequency (flag 4): Time, Unit, Omega
    rv_dEnd  = zeros(0,1);       % [rad] the watched angles at the end of the last phase (NaN: not watched)
    if ~isempty(sct_stop) && sct_stop.l_angle
        rv_dEnd = NaN(numel(sct_stop.iv_delta) + size(sct_stop.im_branchBus, 1), 1);
    end

    % Regularization of the network equations (see the help): "false" algebraic, "true"
    % regularized in every phase, "auto" regularized from the last solved point when the
    % solver fails, for at most r_window: a voltage collapse takes a few RegularizationTime
    % (18 ms with 1e-3 s on IEEE39), a later crossing is the electromechanical dynamics
    % after the network settled on another solution. Without StopOnVoltageCollapse there is
    % no voltage judgement and "auto" is "false"
    sct_reg = struct("s_mode", "false", "r_eps", 1e-4, "l_vstop", true, "r_vc", 0.02);
    for c_name = {"Regularization", "s_mode"; "RegularizationTime", "r_eps"; ...
                  "StopOnVoltageCollapse", "l_vstop"; "StopVoltage", "r_vc"}.'
        if isfield(sct_options, c_name{1})
            sct_reg.(c_name{2}) = sct_options.(c_name{1});
        end
    end
    sct_reg.s_mode   = string(sct_reg.s_mode);
    if sct_reg.s_mode == "auto" && ~sct_reg.l_vstop
        sct_reg.s_mode = "false";
    end
    sct_reg.r_window = max(0.05, 50*sct_reg.r_eps);
    sct_reg.n_step   = 5000;
    ctx.l_reg = sct_reg.s_mode == "true";
    r_tReg    = NaN;         % [s] time from which the network equations were regularized
    if ctx.l_reg
        r_tReg = ts;
    end
    sct_col = struct([]);    % the voltage collapse (flag 3): Time, Bus, Voltage
    s_note  = "";            % why the regularized integration of "auto" was not a voltage collapse
    s_fail  = "";            % why the algebraic form failed before a voltage collapse of "auto"

    c_phase = cell(1,0);
    flag    = 1;
    me_stop = [];       % error of a phase that could not be solved
    tp      = 1;
    while tp <= np

        % Faults, trips, open branches, offsets and inputs of the phase (Scenario.compile)
        ph = sct_event(tp);

        % Trips (a tripped controller gives no output), faults and input events
        ctx = set_phase(ctx, ph);

        t1 = ph.t1;
        t2 = ph.t2;

        % Y of the branch states of the phase
        ctx = SolverODE.set_admittance(ctx, ph.i_Y, false);

        [EM, RM, lv_FBorTC, x0, Mass] = SolverODE.initial_condition(ctx, ph, x0, Mass);
        if ctx.l_reg
            Mass = regularized_mass(ctx, Mass, lv_FBorTC, sct_reg.r_eps);
        end
        [o.EventDefinition, sct_watch] = stop_event(ev_prog, odeProg, sct_dae, ctx, ph, lv_FBorTC, sct_reg, true);

        if ~ctx.l_sparse
            Mass = full(Mass);
        end

        o.InitialTime  = 0;
        o.InitialValue = x0;
        o = SolverODE.set_equations(o, ctx, RM, EM, ~lv_FBorTC, Mass);
        if isfield(sct_options, "PhaseProbe")     % test hook: compare Jacobian and right-hand side
            sct_options.PhaseProbe(o);
        end

        % update reporter
        odeProg.timeoffset = t1;
        odeProg.phase      = tp;
        odeProg.message  = "|";
        if tp~=np
            sr_evti  = sct_event(tp+1).sr_event;
            sr_evti  = sr_evti(~contains(sr_evti,"NoAction"));
            if ~isempty(sr_evti)
                odeProg.message  = "|("+join(sr_evti,",")+": t="+t2+")";
            end
        end

        % The warning of the solver (e.g. why it stopped) goes into output.message
        [s_warn0, id_warn0] = lastwarn();
        lastwarn("");
        sr_phase = {num2str(tp), num2str(t1), num2str(t2)};

        % Consistent initial condition: the differential states keep their values at
        % the start of the phase and only the algebraic variables are solved again.
        % Without differential states the solver stops on the mass matrix.
        try
            x0_ic = x0;  xp0_ic = zeros(0,1);  l_failed = false;
            if nnz(Mass) > 0
                [x0_ic, xp0_ic, l_failed, s_why, me_ic] = CalculateInitialCondition(o, options);
            end
        catch me
            odeProg.OutputFcn([],[],"break");
            ME = MException('GUILDA:SolverODE:PhaseFailed', '%s', ...
                            msg('GUILDA:SolverODE:PhaseFailed', sr_phase{:}, me.message));
            throw(ME.addCause(me))
        end
        sol = [];
        rv_k = [];
        if ~l_failed && tp > 1
            rv_k = start_beyond(sct_watch.sct_g, x0_ic, rv_dEnd);
        end
        if l_failed
            odeProg.OutputFcn([],[],"break");
            me_stop = MException('GUILDA:SolverODE:InitialConditionFailed', '%s', ...
                                 msg('GUILDA:SolverODE:InitialConditionFailed', sr_phase{:}, s_why));
            me_stop = me_stop.addCause(me_ic);
        elseif ~isempty(rv_k)
            % StopOnOutOfStep: an angle jumped beyond StopAngle with the disturbance at the
            % start of the phase; the phase holds only its start
            odeProg.OutputFcn([],[],"break");
            sct_watch.m_hit("k") = rv_k;
            sol = struct("Time", 0, "Solution", x0_ic, "EventIndex", zeros(0,1));
        else
            lv_dif = full(any(o.MassMatrix.MassMatrix ~= 0, 1)).';
            l_solved = false;
            while ~l_solved
                % The solver takes them without its own consistency step, which could move
                % the differential states
                o.InitialValue = x0_ic;
                o.InitialSlope = xp0_ic;
                try
                    % When solving the equation, specify [0, duration of each phase]. With
                    % SampleTime the solver takes the same steps and the output times of the
                    % phase from its start are interpolated (output times given to the solver
                    % would limit its first step to the first interval and change the steps)
                    if r_sample > 0
                        tv = sample_times(ts, t1, t2, r_sample);
                        [f_sol, res] = solutionFcn(o, 0, tv(end));
                        sol = phase_points(res, f_sol, tv);
                    else
                        sol = phase_points(solve(o, 0, t2-t1));
                    end
                catch me

                    if SolverODE.is_false_index_error(ctx, me)
                        [ctx, o] = SolverODE.use_dense(ctx, o, x0, RM, EM, ~lv_FBorTC, sct_options.Verbose, Mass);
                        continue
                    end

                    odeProg.OutputFcn([],[],"break");
                    % NeedBetterY0: the solver did not accept the consistent initial condition
                    s_id = 'GUILDA:SolverODE:PhaseFailed';
                    if endsWith(string(me.identifier), ":NeedBetterY0")
                        s_id = 'GUILDA:SolverODE:UnfeasibleDAE';
                    end
                    ME = MException(s_id, '%s', msg(s_id, sr_phase{:}, me.message));
                    ME = ME.addCause(me);
                    if ~SolverODE.is_numerical_failure(me, o)
                        throw(ME)
                    end
                    me_stop = ME;
                    break
                end
                l_solved = true;
            end
            o.InitialSlope = zeros(0,1);
            if isempty(me_stop) && ~isequal(sol.Solution(lv_dif,1), x0_ic(lv_dif))
                % Not expected: the solver changed the differential states at the start
                odeProg.OutputFcn([],[],"break");
                s_why = sprintf("the solver moved the differential states by up to %g at the start of the phase.", ...
                                  max(abs(sol.Solution(lv_dif,1) - x0_ic(lv_dif))));
                me_stop = MException('GUILDA:SolverODE:InitialConditionFailed', '%s', ...
                                     msg('GUILDA:SolverODE:InitialConditionFailed', sr_phase{:}, s_why));
                sol = [];
                l_failed = NaN;            % not a failure of the network equations
            end
        end

        % "auto": the solver could not solve the network equations (at the start of the
        % phase, or it stopped before the end of the phase): integrate again from the last
        % solved point, for at most r_window, with the regularized network equations; the
        % run is a voltage collapse when a bus voltage falls below StopVoltage
        t_r = NaN;
        l_regEnd = false;
        if sct_reg.s_mode == "auto" && ~ctx.l_reg
            if ~isempty(me_stop) && ~isnan(l_failed) ...
                    && (l_failed || ~endsWith(string(me_stop.cause{1}.identifier), "MassMatrixAllZero"))
                t_r = 0;                   % at the start of the phase (not a phase without differential states)
                x_r = x0_ic;
                if l_failed
                    x_r = x0;
                end
            elseif isempty(me_stop) && sol.Time(end) < (t2-t1) && odeProg.ToBeContinue ...
                    && ~isKey(sct_watch.m_hit, "k") && ~ismember(sct_watch.i_freq, sol.EventIndex)
                t_r = sol.Time(end);       % the last step of the solver
                x_r = sol.Solution(:,end);
            end
        end
        if ~isnan(t_r)
            if isempty(me_stop)                  % why the algebraic form stopped
                s_fail = "the solver stopped at t = " + (t1 + t_r) + " s: " + strtrim(string(lastwarn()));
            else
                s_fail = string(me_stop.message);
            end
            ctx.l_reg = true;
            Mass_r = regularized_mass(ctx, Mass, lv_FBorTC, sct_reg.r_eps);
            % Only the voltage collapse is judged in the regularized restart: the angles and
            % the speeds are not watched there (the phasor of a collapsing bus turns as its
            % voltage falls, so an angle across a branch can pass StopAngle without a loss
            % of synchronism)
            [o.EventDefinition, sct_watch] = stop_event(ev_prog, odeProg, sct_dae, ctx, ph, lv_FBorTC, sct_reg, false);
            o = SolverODE.set_equations(o, ctx, RM, EM, ~lv_FBorTC, Mass_r);
            o.InitialTime  = t_r;
            o.InitialValue = x_r;
            odeProg.timeoffset = t1;             % the same phase: its times stay from t1
            odeProg.phase      = tp;
            o.InitialSlope = zeros(0,1);
            t_e   = min(t2-t1, t_r + sct_reg.r_window);
            sol_r = [];
            [x_ic, xp_ic, l_failed_r, s_why_r] = CalculateInitialCondition(o, options);
            if ~l_failed_r
                o.InitialValue = x_ic;
                o.InitialSlope = xp_ic;
                [s_warn_r, id_warn_r] = lastwarn();  % the message of the algebraic form
                lastwarn("");
                % At most n_step solver steps (a collapse takes a few hundred): a load far
                % beyond the network makes the steps tiny and the integration endless
                f_out = o.SolverOptions.OutputFcn;
                m_step = containers.Map('n', 0);
                o.SolverOptions.OutputFcn = @(t,y,s_flag) count_steps(f_out, m_step, sct_reg.n_step, t, y, s_flag);
                try
                    sol_r = phase_points(solve(o, t_r, t_e));
                catch me
                    if ~SolverODE.is_numerical_failure(me, o) && ~SolverODE.is_false_index_error(ctx, me)
                        ME = MException('GUILDA:SolverODE:PhaseFailed', '%s', msg('GUILDA:SolverODE:PhaseFailed', sr_phase{:}, me.message));
                        throw(ME.addCause(me))
                    end
                    s_why_r = me.message;
                end
                o.SolverOptions.OutputFcn = f_out;
                if ~isempty(sol_r)
                    s_why_r = lastwarn();
                    if m_step("n") > sct_reg.n_step
                        s_why_r = sprintf("more than %d steps of the solver", sct_reg.n_step);
                    end
                end
                lastwarn(s_warn_r, id_warn_r);
                o.InitialSlope = zeros(0,1);
            end
            % The switch to the regularized equations is told (lastwarn keeps the message of
            % the solver for output.message)
            [s_warn_r, id_warn_r] = lastwarn();
            show_msg("warning", "GUILDA:SolverODE:Regularized", string(t1 + t_r), string(sct_reg.r_eps), string(sct_reg.r_vc));
            lastwarn(s_warn_r, id_warn_r);
            % The result keeps the regularized part up to where it stopped, whatever stopped
            % it (the voltage collapse, the end of r_window, the solver, n_step, TimeLimit)
            if ~isempty(sol_r)
                if isempty(sol)
                    sol = sol_r;
                else
                    sol = struct("Time", [sol.Time, sol_r.Time], "Solution", [sol.Solution, sol_r.Solution], ...
                                 "EventIndex", sol_r.EventIndex);
                end
                r_tReg = t1 + t_r;
            end
            if ~isempty(sol_r) && ismember(sct_watch.i_collapse, sol_r.EventIndex)
                me_stop = [];
            else
                l_regEnd = true;           % the run ends with the regularized part
                if ~isempty(sol_r) && sol_r.Time(end) >= t_e
                    xe = sol_r.Solution(:,end);
                    [r_vmin, k] = min(hypot(xe(sct_watch.iv_re), xe(sct_watch.iv_im)));
                    s_note = sprintf("kept every bus voltage above StopVoltage = %g pu up to t = %g s (lowest then: %s %.3g pu)", ...
                                     sct_reg.r_vc, t1 + t_e, sct_dae.sv_bus(sct_watch.iv_bus(k)), r_vmin);
                elseif ~isempty(sol_r)
                    s_note = sprintf("stopped at t = %g s above StopVoltage = %g pu (%s)", ...
                                     t1 + sol_r.Time(end), sct_reg.r_vc, strtrim(string(s_why_r)));
                else
                    s_note = "could not be integrated either (" + strtrim(string(s_why_r)) + ")";
                end
                s_note = sprintf("Integrated from t = %g s with the regularized network equations " + ...
                                 "(RegularizationTime = %g s), the network %s, so this is a numerical failure, not a voltage collapse.", ...
                                 t1 + t_r, sct_reg.r_eps, s_note);
                ctx.l_reg = false;
            end
        end
        if isempty(sol)                  % no point of the phase (it could not be solved)
            flag = -1;
            break
        end
        s_warn = lastwarn();
        if isempty(s_warn)
            lastwarn(s_warn0, id_warn0);
        end

        c_phase{tp} = SolverODE.phase_result(ctx, ph, struct('Time', (sol.Time + t1)', 'Solution', (EM * sol.Solution).'));
        if ismember(sct_watch.i_collapse, sol.EventIndex)
            % Voltage collapse: the lowest bus voltages (at most three) at the stop
            xe = sol.Solution(:,end);
            [rv_v, iv_k] = sort(hypot(xe(sct_watch.iv_re), xe(sct_watch.iv_im)));
            iv_k = iv_k(1:min(3, numel(iv_k)));
            sct_col = struct("Time", sol.Time(end) + t1, "Bus", sct_dae.sv_bus(sct_watch.iv_bus(iv_k)), ...
                             "Voltage", rv_v(1:numel(iv_k)));
            flag = 3;
            break
        end
        if isKey(sct_watch.m_hit, "k")
            % StopOnOutOfStep: the angle (component or branch, side +1 or -1) that reached StopAngle
            rv_k = sct_watch.m_hit("k");
            sct_out = struct("Time", sol.Time(end) + t1, "Unit", sct_watch.sv_unit(rv_k(1)), ...
                             "Reference", sct_watch.sv_ref(rv_k(1)), "Angle", rv_k(2)*sct_stop.r_angle);
            s_what  = sct_watch.sv_what(rv_k(1));
            flag = 2;
            break
        end
        if ismember(sct_watch.i_freq, sol.EventIndex)
            % StopOnFrequency: the unit with the largest speed deviation at the stop
            xe = sol.Solution(:,end);
            [~, k] = max(abs(xe(sct_watch.iv_w)));
            sct_frq = struct("Time", sol.Time(end) + t1, "Unit", sct_dae.sv_comp(sct_watch.iv_wComp(k)), ...
                             "Omega", xe(sct_watch.iv_w(k)));
            flag = 4;
            break
        end
        if l_regEnd || ~isempty(me_stop) || sol.Time(end) < (t2-t1)
            if odeProg.ToBeContinue
                flag = -1;
            else
                flag = 0;
            end
            break;
        end

        if ~isempty(sct_watch.sct_g)              % the angles at the end of the phase
            rv_dEnd(:) = NaN;
            rv_dEnd(sct_watch.sct_g.iv_gid) = angle(unit_phasors(sct_watch.sct_g, sol.Solution(:,end)));
        end
        [x0, Mass] = SolverODE.getNextPhase(ctx, reshape(sol.Solution(:,end),[],1), Mass, RM, EM);

        tp = tp + 1;
    end

    output = struct();
    if isempty(c_phase)
        output.tEnd    = ts;
    else
        output.tEnd    = c_phase{end}.t(end);
    end
    output.nPhases     = np;
    output.nPhasesDone = tp - 1;
    output.isSparse    = ctx.l_sparse;
    output.exception   = me_stop;
    output.outOfStep   = sct_out;
    switch flag
        case 1
            output.message = sprintf("The simulation reached t = %g s (%d phases).", output.tEnd, np);
        case 2
            output.message = sprintf("The simulation stopped at t = %g s by StopOnOutOfStep: %s reached %+g deg (StopAngle = %g deg).", ...
                                     output.tEnd, s_what, sct_out.Angle, sct_stop.r_angle);
        case 4
            output.message = sprintf("The simulation stopped at t = %g s by StopOnFrequency: the speed deviation omega of %s reached %+.4g pu " + ...
                                     "(StopFrequency = %g pu).", output.tEnd, sct_frq.Unit, sct_frq.Omega, sct_stop.r_freq);
        case 3
            s_low = join(compose("%s %.3g", sct_col.Bus(:), sct_col.Voltage(:)), ", ");
            if sct_reg.s_mode == "true"
                s_where = sprintf("With the regularized network equations (RegularizationTime = %g s)", sct_reg.r_eps);
            else
                s_where = sprintf("The network equations have no solution after t = %g s. " + ...
                                  "Integrated from that point with the regularized network equations (RegularizationTime = %g s)", ...
                                  r_tReg, sct_reg.r_eps);
            end
            output.message = sprintf("%s, the voltage of %s fell below StopVoltage = %g pu at t = %g s, " + ...
                                     "so the run is judged a voltage collapse (lowest |V| [pu]: %s). " + ...
                                     "The result holds the regularized part from t = %g s.", ...
                                     s_where, sct_col.Bus(1), sct_reg.r_vc, output.tEnd, s_low, r_tReg);
            if sct_reg.s_mode == "auto"
                output.message = output.message + newline + "Failure of the algebraic network equations: " + s_fail;
            end
        case 0
            output.message = sprintf("The simulation stopped at t = %g s of %g s in phase %d: the computation time exceeded TimeLimit = %g s. " + ...
                                     "Increase TimeLimit (Inf for no limit).", output.tEnd, te, tp, sct_options.TimeLimit);
        otherwise
            l_kept = ~isnan(r_tReg) && sct_reg.s_mode == "auto";
            if l_kept
                % The regularized restart ended without a voltage collapse (s_note says how)
                output.message = sprintf("The simulation stopped at t = %g s of %g s in phase %d (t = [%g, %g] s). " + ...
                                         "The algebraic network equations failed: %s", ...
                                         output.tEnd, te, tp, sct_event(tp).t1, sct_event(tp).t2, s_fail);
                output.message = output.message + newline + "Try a smaller Tolerance or MaxStep, the other Solver, or check the model.";
            elseif ~isempty(me_stop)
                output.message = sprintf("The simulation stopped at t = %g s of %g s. %s\n" + ...
                                         "Try a smaller Tolerance or MaxStep, the other Solver, or check the model and the events.", ...
                                         output.tEnd, te, me_stop.message);
            elseif isempty(s_warn)
                s_warn = "(no message from the solver)";
            end
            if isempty(me_stop) && ~l_kept
                output.message = sprintf("The solver stopped at t = %g s of %g s in phase %d (t = [%g, %g] s). " + ...
                                         "Solver (time from the start of the phase): %s\n" + ...
                                         "Try a smaller Tolerance or MaxStep, the other Solver, or check the model.", ...
                                         output.tEnd, te, tp, sct_event(tp).t1, sct_event(tp).t2, strtrim(s_warn));
            end
            if s_note ~= ""
                output.message = output.message + newline + s_note;
            end
    end
    if sct_options.Verbose
        disp(output.message)
    end

    % Trajectories of the phases
    n_var = numel(ctx.iv_var);
    sol = reshape(c_phase, [], 1);
    sct_sol = struct();
    sct_sol.rv_t        = cell2mat([{zeros(0,1)}; cellfun(@(T) T.t, sol, 'UniformOutput', false)]);
    sct_sol.rm_variable = cell2mat([{zeros(0,n_var)}; cellfun(@(T) T.x, sol, 'UniformOutput', false)]);
    sct_sol.rm_I        = cell2mat([{zeros(0,2*ctx.n_bus)}; cellfun(@(T) T.i, sol, 'UniformOutput', false)]);
    sct_sol.rm_Icomponent = cell2mat([{zeros(0,2*numel(ctx.c_comp))}; cellfun(@(T) T.ic, sol, 'UniformOutput', false)]);
    sct_sol.rv_phase    = repelem((1:numel(sol)).', cellfun(@(T) numel(T.t), sol));
    sct_sol.iv_Y        = reshape([sct_event(sct_sol.rv_phase).i_Y], [], 1);
    sct_sol.r_tRegularized = r_tReg;
end


function ctx = set_phase(ctx, ph)
% The trips, faults and input events of a phase in the context (positions of sct_event).
% A connection whose source (component, local controller, global controller) is tripped
% is left out, as if the source were not connected: an input whose main source ("observe"
% or "local") is tripped takes its equilibrium value, and a "global" connection adds
% nothing. The input events become functions of the time from the start of the phase: a
% constant, or one interpolant per input row ("foh": linear, "spline"; the end values
% outside the points).
    arguments (Input)
        ctx  % Context of the run.
        ph   % Data of the phase (an element of sct_event).
    end
    arguments (Output)
        ctx  % Context with lv_compOn, lv_lcOn, lv_gcOn, lv_fault, rv_e, S_sig, S_var, c_input, iv_inputAll.
    end
    ctx.lv_compOn = true(numel(ctx.c_comp), 1);
    ctx.lv_compOn(ph.iv_tripComp) = false;
    ctx.lv_lcOn   = true(numel(ctx.c_lc), 1);
    ctx.lv_lcOn(ph.iv_tripLC) = false;
    ctx.lv_gcOn   = true(numel(ctx.c_gc), 1);
    ctx.lv_gcOn(ph.iv_tripGC) = false;
    ctx.lv_fault  = false(ctx.n_bus, 1);
    ctx.lv_fault(ph.iv_faultBus) = true;

    % Connections from tripped sources (the source block of each connection: build_index)
    cn = ctx.sct_conn;
    lv_cut = false(size(cn.iv_in));
    for c_src = {cn.iv_comp, ctx.lv_compOn; cn.iv_lc, ctx.lv_lcOn; cn.iv_gc, ctx.lv_gcOn}.'
        [iv_blk, lv_on] = c_src{:};
        lv_has = iv_blk > 0;
        lv_cut(lv_has) = lv_cut(lv_has) | ~lv_on(iv_blk(lv_has));
    end
    if any(lv_cut)
        lv_sig = cn.lv_sig & ~lv_cut;
        lv_var = ~cn.lv_sig & ~lv_cut;
        ctx.S_sig = sparse(cn.iv_in(lv_sig), cn.iv_src(lv_sig), 1, numel(ctx.iv_in), ctx.n_s);
        ctx.S_var = sparse(cn.iv_in(lv_var), cn.iv_src(lv_var), 1, numel(ctx.iv_in), ctx.n_z);
        ctx.rv_e  = ctx.rv_e0;
        iv_eq = cn.iv_in(lv_cut & cn.lv_main);
        ctx.rv_e(iv_eq) = ctx.rv_z0(ctx.iv_in(iv_eq));
    else
        ctx.S_sig = ctx.S_sig0;
        ctx.S_var = ctx.S_var0;
        ctx.rv_e  = ctx.rv_e0;
    end

    i0 = ctx.iv_in(1) - 1;           % the input events act on the rows of the inputs (iv_in)
    n_ev = size(ph.c_input, 1);
    ctx.c_input = cell(n_ev, 1);
    iv_all = zeros(0,1);
    sct_method = struct("foh", "linear", "spline", "spline");
    for m = 1:n_ev
        [iv_row, rv_t, rm_v, s_method] = ph.c_input{m,:};
        ev = struct("iv", ctx.iv_var(iv_row) - i0, "rv_v", [], "c_F", {{}});
        if isscalar(rv_t)
            ev.rv_v = reshape(rm_v(1,:), [], 1);
        elseif s_method == "zoh"
            ev.rv_v = reshape(rm_v(max(1, nnz(rv_t <= 0)), :), [], 1);
        else
            ev.c_F = cell(size(rm_v,2), 1);
            for c = 1:size(rm_v,2)
                ev.c_F{c} = griddedInterpolant(rv_t, rm_v(:,c), sct_method.(s_method), "nearest");
            end
        end
        ctx.c_input{m} = ev;
        iv_all = union(iv_all, ev.iv);
    end
    ctx.iv_inputAll = iv_all;
end


function [ev, sct_watch] = stop_event(ev_prog, odeProg, sct_dae, ctx, ph, lv_FBorTC, sct_reg, l_watch)
% Event definition of a phase: the progress event (TimeLimit); the local angles and the
% speed deviations of sct_dae.sct_stop (simulateFcn_stop_condition) when they are asked
% and l_watch is true (false in the regularized restart of "auto", which judges only the
% voltage collapse);
% and, while the network equations are regularized (ctx.l_reg) with StopOnVoltageCollapse,
% the collapse event min|V| - StopVoltage over the buses that are not faulted in the phase
% (stops when it crosses 0 downward). The speed event StopFrequency - max|omega| over the
% components that are not tripped likewise. The angles are those of the components that
% are not tripped, on a bus that is not faulted (e^(j*delta)*conj(V)), and of the branches
% that join their buses in the phase (sct_dae.c_Ybranch), neither end faulted
% (V_from*conj(V_to)*e^(-j*phase)). For each, with u = that phasor over its magnitude
% (u = e^(j*Delta)) and A = StopAngle, the event Im(u e^(-jA)) + Re(u e^(-jA)) - 1 rises
% through 0 when Delta rises through A and Im(u e^(jA)) - Re(u e^(jA)) + 1 falls through 0
% when Delta falls through -A; both are continuous in Delta (also at A = 180 deg, where a
% wrapped angle jumps). Their other zero (Delta = A + 90 deg and -A - 90 deg) is rejected by
% the callback unless it is beyond A: it stops when Re(u e^(-+jA)) > 0.5 (cos 0 = 1 at a
% crossing of +-A, cos 90 deg = 0 at the other zero) or |Delta| > A, and keeps [pair,
% side] in m_hit("k").
    arguments (Input)
        ev_prog    % odeEvent of the progress (odeProg.Events, the TimeLimit check).
        odeProg    % ProgressGUILDA of the run.
        sct_dae    % Data of the run (sct_stop: stop conditions, empty: none; sv_comp, sv_branch, sv_bus, c_Ybranch).
        ctx        % Context of the run (iv_var, iv_Vre, iv_Vim, lv_fault, l_reg).
        ph         % Data of the phase (an element of sct_event).
        lv_FBorTC  % True for the entries of the full vector left out in the phase.
        sct_reg    % Regularization settings of the run (l_vstop, r_vc [pu] StopVoltage).
        l_watch    % False to leave out the angles and the speeds (the regularized restart of "auto").
    end
    arguments (Output)
        ev         % odeEvent of the phase.
        sct_watch  % iv_step, i_freq, i_collapse (positions of the events in EventIndex, empty or 0 without them); m_hit (containers.Map, "k" = [pair, side] of an angle stop); sct_g (the angle pairs: reduced positions, phase shifts, A, iv_gid = position among the components with delta, then the branches; empty without them); sv_unit, sv_ref, sv_what (Unit, Reference and the text of each angle pair); iv_w, iv_wComp (reduced positions of omega, positions in c_comp); iv_re, iv_im, iv_bus (reduced positions of Vre, Vim of the buses iv_bus of the collapse event).
    end
    sct_watch = struct("iv_step", zeros(1,0), "i_freq", 0, "i_collapse", 0, "m_hit", containers.Map(), "sct_g", struct([]), ...
                       "sv_unit", strings(0,1), "sv_ref", strings(0,1), "sv_what", strings(0,1), ...
                       "iv_w", [], "iv_wComp", [], "iv_re", [], "iv_im", [], "iv_bus", []);
    iv_red = cumsum(~lv_FBorTC);              % position in the reduced vector
    iv_re  = @(iv_b) iv_red(ctx.iv_Vre(iv_b));
    iv_im  = @(iv_b) iv_red(ctx.iv_Vim(iv_b));
    c_fcn  = {@(t,x) odeProg.Events(t)};
    sv_dir = "both";
    sv_res = "stop";
    sct_stop = struct([]);
    if isfield(sct_dae, "sct_stop") && l_watch
        sct_stop = sct_dae.sct_stop;
    end

    % Local angles: components (delta and the terminal bus) and branches (both ends)
    if ~isempty(sct_stop) && sct_stop.l_angle
        lv_c = ~ismember(sct_stop.iv_deltaComp, ph.iv_tripComp) & ~ctx.lv_fault(sct_stop.iv_deltaBus);
        im_br = sct_stop.im_branchBus;
        lm_fb = reshape(ctx.lv_fault(max(im_br(:), 1)), size(im_br));   % (a vector index of one branch would keep the column shape)
        lv_b = all(im_br > 0, 2) & ~any(lm_fb, 2);
        if isfield(sct_dae, "c_Ybranch")
            Yb = sct_dae.c_Ybranch{ph.i_Y};
            lv_b = lv_b & reshape(Yb(1,2,:) ~= 0 | Yb(2,1,:) ~= 0, [], 1);
        end
        iv_c = find(lv_c);
        iv_b = find(lv_b);
        n_p  = numel(iv_c) + numel(iv_b);
        if n_p > 0
            iv_d  = iv_red(ctx.iv_var(sct_stop.iv_delta(iv_c)));
            iv_cb = sct_stop.iv_deltaBus(iv_c);
            iv_f  = im_br(iv_b, 1);
            iv_t  = im_br(iv_b, 2);
            rv_e  = exp(-1j*sct_stop.rv_shift(iv_b));
            sct_g = struct("iv_d", iv_d, "iv_cre", iv_re(iv_cb), "iv_cim", iv_im(iv_cb), ...
                           "iv_fre", iv_re(iv_f), "iv_fim", iv_im(iv_f), "iv_tre", iv_re(iv_t), "iv_tim", iv_im(iv_t), ...
                           "rv_e", rv_e, "c_A", exp(1j*sct_stop.r_angle*pi/180), "r_A", sct_stop.r_angle*pi/180, ...
                           "iv_gid", [iv_c; numel(sct_stop.iv_delta) + iv_b]);
            sct_watch.sct_g = sct_g;
            c_fcn{end+1} = @(t,x) angle_events(sct_g, x);
            sv_dir = [sv_dir, repmat("ascending", 1, n_p), repmat("descending", 1, n_p)];
            sv_res = [sv_res, repmat("callback", 1, 2*n_p)];
            sct_watch.iv_step = 1 + (1:2*n_p);
            sv_bus = sct_dae.sv_bus;
            sv_cmp = sct_dae.sv_comp(sct_stop.iv_deltaComp(iv_c));
            sv_brc = sct_dae.sv_branch(iv_b);
            sct_watch.sv_unit = [sv_cmp; sv_brc];
            sct_watch.sv_ref  = [sv_bus(iv_cb); sv_bus(iv_t)];
            sct_watch.sv_what = ["the internal angle of " + sv_cmp + " from its terminal bus " + sv_bus(iv_cb); ...
                                 "the angle across " + sv_brc + " (" + sv_bus(iv_f) + " minus " + sv_bus(iv_t) + ")"];
        end
    end

    % Speed deviations
    if ~isempty(sct_stop) && sct_stop.l_freq
        lv_w = ~ismember(sct_stop.iv_omegaComp, ph.iv_tripComp);
        if any(lv_w)
            iv_w  = iv_red(ctx.iv_var(sct_stop.iv_omega(lv_w)));
            r_frq = sct_stop.r_freq;
            c_fcn{end+1} = @(t,x) r_frq - max(abs(x(iv_w)));
            sv_dir(end+1) = "descending";
            sv_res(end+1) = "stop";
            sct_watch.i_freq   = numel(sv_dir);
            sct_watch.iv_w     = iv_w;
            sct_watch.iv_wComp = sct_stop.iv_omegaComp(lv_w);
        end
    end

    % Voltage collapse
    iv_bus = find(~ctx.lv_fault);
    if ctx.l_reg && sct_reg.l_vstop && ~isempty(iv_bus)
        iv_cre = iv_re(iv_bus);
        iv_cim = iv_im(iv_bus);
        r_vc   = sct_reg.r_vc;
        c_fcn{end+1} = @(t,x) min(hypot(x(iv_cre), x(iv_cim))) - r_vc;
        sv_dir(end+1) = "descending";
        sv_res(end+1) = "stop";
        sct_watch.i_collapse = numel(sv_dir);
        sct_watch.iv_re  = iv_cre;
        sct_watch.iv_im  = iv_cim;
        sct_watch.iv_bus = iv_bus;
    end

    if isscalar(c_fcn)
        ev = ev_prog;
        return
    end
    ev = odeEvent("EventFcn", @(t,x) event_values(c_fcn, t, x), "Response", sv_res, "Direction", sv_dir);
    if ~isempty(sct_watch.iv_step)
        m_hit = sct_watch.m_hit;
        n_p   = numel(sct_watch.iv_step)/2;
        ev.CallbackFcn = @(t,y,ie) angle_callback(sct_g, m_hit, n_p, y, ie);   % 3 inputs: a 4th would pass Parameters to the ODE functions
    end
end


function rv_v = event_values(c_fcn, t, x)
% Values of the event functions of a phase, one column (stop_event).
    arguments (Input)
        c_fcn (1,:) cell    % Event functions @(t,x).
        t     (1,1) double  % [s] Time from the start of the phase.
        x     (:,1) double  % Reduced vector of the phase.
    end
    arguments (Output)
        rv_v  (:,1) double  % Their values, in order.
    end
    c_v = cell(numel(c_fcn), 1);
    for k = 1:numel(c_fcn)
        c_v{k} = double(c_fcn{k}(t, x));
    end
    rv_v = vertcat(c_v{:});
end


function rv_g = angle_events(sct_g, x)
% Values of the angle events: for each pair the rising event at +A, then for each pair the
% falling event at -A (see stop_event).
    arguments (Input)
        sct_g (1,1) struct  % Reduced positions of the pairs and the phase shifts (stop_event).
        x     (:,1) double  % Reduced vector of the phase.
    end
    arguments (Output)
        rv_g  (:,1) double  % 2 * number of pairs.
    end
    u = unit_phasors(sct_g, x);
    w = u*conj(sct_g.c_A);                   % e^(j(Delta - A))
    v = u*sct_g.c_A;                         % e^(j(Delta + A))
    rv_g = [imag(w) + real(w) - 1; imag(v) - real(v) + 1];
end


function u = unit_phasors(sct_g, x)
% e^(j*Delta) of each pair: the components, then the branches.
    arguments (Input)
        sct_g (1,1) struct  % Reduced positions of the pairs and the phase shifts (stop_event).
        x     (:,1) double  % Reduced vector of the phase.
    end
    arguments (Output)
        u (:,1) double  % Unit phasors (1 where a voltage is 0).
    end
    z = [exp(1j*x(sct_g.iv_d)).*(x(sct_g.iv_cre) - 1j*x(sct_g.iv_cim)); ...
         (x(sct_g.iv_fre) + 1j*x(sct_g.iv_fim)).*(x(sct_g.iv_tre) - 1j*x(sct_g.iv_tim)).*sct_g.rv_e];
    r = abs(z);
    u = ones(size(z));
    u(r > 0) = z(r > 0)./r(r > 0);
end


function rv_k = start_beyond(sct_g, x, rv_dEnd)
% The angle pair that jumped beyond StopAngle at the start of a phase, [pair, side] (empty:
% none). An angle watched at the end of the previous phase continues from there by the
% smaller rotation (a jump across 180 deg counts as passing it) and counts only when it was
% within StopAngle there; another one is the wrapped angle.
    arguments (Input)
        sct_g              % Angle pairs of the phase (stop_event; empty: none).
        x       (:,1) double  % Reduced vector at the start of the phase.
        rv_dEnd (:,1) double  % [rad] Angles at the end of the previous phase by pair id (NaN: not watched).
    end
    arguments (Output)
        rv_k  % [pair, side] or empty.
    end
    rv_k = [];
    if isempty(sct_g)
        return
    end
    u  = unit_phasors(sct_g, x);
    rv_d = angle(u);
    rv_p = rv_dEnd(sct_g.iv_gid);
    lv_p = ~isnan(rv_p);
    rv_d(lv_p) = rv_p(lv_p) + angle(u(lv_p).*exp(-1j*rv_p(lv_p)));
    rv_d(lv_p & abs(rv_p) >= sct_g.r_A) = 0;     % beyond already at the end of the previous phase
    [r_max, i_p] = max(abs(rv_d));
    if r_max >= sct_g.r_A
        rv_k = [i_p, sign(rv_d(i_p))];
    end
end


function l_stop = angle_callback(sct_g, m_hit, n_p, y, ie)
% Callback of the angle events: stops at a crossing of +-StopAngle (Re(u e^(-+jA)) > 0.5),
% or at the other zero of the event when it is beyond StopAngle (a step of the solver went
% past the crossing), and keeps [pair, side] in m_hit("k"); proceeds otherwise.
    arguments (Input)
        sct_g (1,1) struct  % Reduced positions of the pairs and the phase shifts (stop_event).
        m_hit                % containers.Map of the stop.
        n_p   (1,1) double  % Number of pairs.
        y                    % Reduced vector at the event.
        ie                   % Indices of the events in the event vector (the first is the progress).
    end
    arguments (Output)
        l_stop (1,1) logical  % True to stop the integration.
    end
    l_stop = false;
    u = unit_phasors(sct_g, y);
    for i_e = reshape(ie, 1, [])
        k = i_e - 1;                         % position among the angle events
        if k < 1 || k > 2*n_p
            continue
        end
        i_p = mod(k-1, n_p) + 1;
        r_s = 1 - 2*(k > n_p);               % +1: +A, -1: -A
        if real(u(i_p)*sct_g.c_A^(-r_s)) > 0.5 || abs(angle(u(i_p))) > sct_g.r_A
            m_hit("k") = [i_p, r_s]; %#ok<NASGU>  (containers.Map is a handle)
            l_stop = true;
            return
        end
    end
end


function l_stop = count_steps(f_out, m_step, n_step, t, y, s_flag)
% OutputFcn of the regularized integration of "auto": the progress display f_out, and a
% stop after n_step steps of the solver (the count is in the handle m_step("n")).
    arguments (Input)
        f_out         % OutputFcn of the progress display.
        m_step        % containers.Map with the count "n".
        n_step (1,1) double  % Largest number of steps.
        t             % Times of the step (empty at "done").
        y             % Values of the step.
        s_flag        % "init", "done" or empty.
    end
    arguments (Output)
        l_stop (1,1) logical  % True to stop the solver.
    end
    l_stop = logical(f_out(t, y, s_flag));
    if isempty(s_flag)
        m_step("n") = m_step("n") + numel(t);
        l_stop = l_stop || m_step("n") > n_step;
    end
end


function Mass = regularized_mass(ctx, Mass, lv_FBorTC, r_eps)
% Mass matrix of a phase with the regularized network equations: RegularizationTime on the
% diagonal of the rows of V of the buses that are not faulted (the other rows unchanged).
    arguments (Input)
        ctx        % Context of the run (iv_V).
        Mass       % Reduced mass matrix of the phase.
        lv_FBorTC  % True for the entries of the full vector left out in the phase.
        r_eps      (1,1) double  % [s] RegularizationTime.
    end
    arguments (Output)
        Mass  % Reduced mass matrix with r_eps on the rows of V.
    end
    iv_red = cumsum(~lv_FBorTC);
    iv_V   = ctx.iv_V(~lv_FBorTC(ctx.iv_V));
    iv     = iv_red(iv_V);
    Mass(sub2ind(size(Mass), iv, iv)) = r_eps;
end


function tv = sample_times(ts, t1, t2, r_sample)
% Output times of a phase from its start: 0, the times ts + k*r_sample inside (t1, t2) and
% t2 - t1 (the grid is the same for the whole run)
    arguments (Input)
        ts       (1,1) double  % [s] Start time of the run.
        t1       (1,1) double  % [s] Start of the phase.
        t2       (1,1) double  % [s] End of the phase.
        r_sample (1,1) double  % [s] SampleTime (positive).
    end
    arguments (Output)
        tv       (1,:) double  % [s] Times from the start of the phase, increasing.
    end
    r_tol = 1e-9*r_sample;                    % a grid time at a boundary is the boundary
    rv_k  = ceil((t1-ts)/r_sample - 1e-9) : floor((t2-ts)/r_sample + 1e-9);
    tg    = ts + rv_k*r_sample;
    tg    = tg(tg > t1 + r_tol & tg < t2 - r_tol);
    tv    = [0, tg - t1, t2 - t1];
end
