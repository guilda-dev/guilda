function [result, flag, output] = simulate(obj, s_scenario, opt)
% Simulate one scenario of the network over time and return a ResultODE (or a struct).
%
% Time simulation of the network from its equilibrium: the DAE of the buses, components
% and controllers is integrated over time, with the disturbances of the scenario
% s_scenario (Scenario: bus faults, unit trips, branch openings, state offsets, input
% changes). The scenario is chosen by its tag among the scenarios of the network
% (net.add_scenario); a tag that is not one stops with GUILDA:PowerNetwork:ScenarioNotFound,
% which lists the tags. A run without disturbance uses a scenario without disturbances.
%
% The time is the Time of the scenario ([0, 10] unless set), or the Time option of the
% call. The settings are the TimeSimulation section of GUILDA.setting, the defaults of the
% Name-Value options; an option given in the call replaces one setting for this call only
% (the settings file and the scenario are not changed). The options go to net.solver_ODE as
% they are (Progress true/false as "dialog"/"none"). A name that is not an option stops
% with the error of the MATLAB arguments block.
% It stops with an error naming the remedy when the network is not initialized or was
% edited after net.initialize. flag is
%
% - 1 when the simulation reached the end time,
% - 2 when it stopped by StopOnOutOfStep (a local angle reached StopAngle),
% - 3 when it stopped as a voltage collapse (StopOnVoltageCollapse, Regularization, below),
% - 4 when it stopped by StopOnFrequency (a speed deviation reached StopFrequency),
% - 0 when it stopped by TimeLimit,
% - -1 when the solver stopped early.
%
% Unless flag is 1, result holds the trajectories up to output.tEnd, and except for flag
% 2 a warning GUILDA:PowerNetwork:SimulationIncomplete tells it, whether or not flag is
% requested. A positive flag is a run that ended as asked or was judged (result.l_success
% is true). To write the result to a file, call result.export(...). The verdict is not
% computed here: call result.judge_out_of_step().
%
% With StopOnOutOfStep=true (the default) the run stops when a local angle reaches
% +StopAngle or -StopAngle [deg] (0 < StopAngle <= 180, default 180), without a reference
% machine: (a) the internal angle delta of a component with that state (synchronous
% generators, GFM inverters) minus the angle of its terminal bus voltage, (b) the angle across a
% branch, the voltage angle of its from end minus that of its to end minus the phase
% shift of a transformer. A tripped component, a branch that does not join its buses in
% the phase (opened, or all circuits grounded) and a faulted bus are left out. The angles
% are watched as phasors, so that a crossing of exactly 180 deg (where a wrapped angle
% jumps) is found; an angle already beyond StopAngle at the start of a phase does not stop
% the run. flag is 2, the trajectories end at that time (output.tEnd), output.outOfStep
% holds Time, Unit (the component or the branch), Reference (its terminal bus, or the to
% bus of the branch) and Angle (+StopAngle or -StopAngle, Unit minus Reference), and no
% warning is given (output.outOfStep is empty otherwise). StopOnOutOfStep=false runs a
% case that loses synchronism to the end time.
% With StopOnFrequency=true the run stops when the speed deviation |omega| [pu] from the
% network frequency of a component with the state omega (synchronous generators, VSG)
% that is not tripped reaches StopFrequency: flag is 4, output.message names the
% component, the time and the speed, and the warning SimulationIncomplete tells it.
%
% Regularization decides how the network equations (the current balance of the buses,
% sum of the component currents = Y V) are solved. With false they are algebraic: when a
% load ramp or an event leaves them without a solution (a voltage collapse, the
% saddle-node of the network equations), the solver stops with flag -1. With true the bus
% voltages follow them with the small time constant eps = RegularizationTime in every
% phase, eps dV/dt = j (sum of I_component - Y V) (V and I complex, per bus): for a
% lossless network this is the gradient flow of the energy function, so its equilibria
% are the solutions of the network equations and the normal (high-voltage) solution is
% asymptotically stable; as eps -> 0 the trajectories approach those of false. With
% "auto" (the default) the network equations are algebraic as with false, and only when
% the solver fails (it stops in a phase, or a phase cannot start; not a phase without
% differential states) the run is integrated again from the last solved point with the
% regularized equations, for at most max(0.05 s, 50 RegularizationTime) and 5000 steps of
% the solver, and not beyond the phase; the warning GUILDA:SolverODE:Regularized tells the
% time of the failure and how to avoid this (Regularization=false). StopOnVoltageCollapse
% (true by default) is the voltage judgement: with true or "auto", when
% the voltage of a bus that is not faulted falls below StopVoltage while the
% regularized equations are integrated, the run stops with flag 3 and output.message
% names the bus and the time ("... so the run is judged a voltage collapse"; it also gives
% the lowest bus voltages and, with "auto", why the algebraic form failed); the warning
% GUILDA:PowerNetwork:SimulationIncomplete tells it. The result then holds the
% regularized part, a few tens of milliseconds from the failure to the threshold, after
% result.r_tRegularized (at the steps of the solver, also with SampleTime). In the
% regularized part of "auto" only the voltage collapse is judged: StopOnOutOfStep and
% StopOnFrequency do not watch it (the phasor of a collapsing bus turns as its voltage
% falls, so an angle across a branch can pass StopAngle without a loss of synchronism);
% true watches them in every phase. When the regularized integration of "auto" keeps
% every voltage above StopVoltage (the network settled on another solution) or its solver
% stops, the run stops with flag -1 (0 when TimeLimit stops it), the result holds the
% regularized part up to that time after result.r_tRegularized, and output.message says
% that this is a numerical failure, not a voltage collapse; when it cannot be integrated
% at all, the result ends at the failure as with false. Up to the failure, "auto" gives
% the same trajectories as false. With StopOnVoltageCollapse=false there is no voltage judgement:
% "auto" is then false (flag -1 at the failure), and true integrates the regularized
% equations to the end or until the solver stops.
% With SampleTime > 0 the times of the result are t0 + k*SampleTime and the start and end
% of each phase (a boundary appears twice), with the values of the solver at those times
% (interpolated); the steps of the solver do not change (use MaxStep), and a run that
% stops early ends at the time it stopped. The progress display does not move during a
% phase with SampleTime. NaN or 0 records the solver steps.
%
% With Format="struct", result is a struct that mirrors the model hierarchy, for repeated
% runs: result.t (the times, shared by every table), result.a_Bus{i}.V, .I, .P, .Q,
% result.a_Bus{i}.a_Component{j}.x, .u, .I (the current the component injects),
% .a_LocalController{k}.x, .u (nested as in the model), result.a_GlobalController{k}.x, .u
% (one column <input>_<unit tag> per controlled unit). Each is a table with one variable
% per name, without a Time column; each element has s_tag. The outputs y are not computed
% (use result.rm_output of a ResultODE).
%
% <@Examples>
% ```matlab
% net.initialize();
% sc = net.add_scenario("fault", Time=[0, 10]);
% sc.add_fault("B008", [1, 1.05]);
% [res, flag] = net.simulate("fault", Progress="none", TimeLimit=Inf);
% res.odeResults.Bus(1).Component(1).X.omega    % frequency deviation of a generator
% res.plot_trajectory(Quantity="omega");
% ```
%
% The time and the settings of one call:
%
% ```matlab
% res = net.simulate("fault", Time=[0, 20]);                   % sc.Time is not changed
% res = net.simulate("fault", Tolerance=1e-8, MaxStep=0.01);   % this call only
% res = net.simulate("fault", SampleTime=0.01);                % t = 0, 0.01, 0.02, ...
% [res, flag, output] = net.simulate("fault", StopAngle=90);   % StopOnOutOfStep=true
% output.outOfStep                                             % when flag == 2
% res = net.simulate("fault", StopOnOutOfStep=false);          % to the end, also out of step
% [res, flag] = net.simulate("fault", StopOnFrequency=true, StopFrequency=0.02);  % flag 4
% [res, flag, output] = net.simulate("fault", Regularization=false); % flag -1 at a voltage collapse
% res = net.simulate("fault", Regularization=true, RegularizationTime=1e-5);
% res.r_tRegularized                                           % start of the regularized part
% GUILDA.setting("TimeSimulation", Tolerance=1e-8)             % every later run
% res.export("fault.csv");
% ```
%
% Repeated runs without a ResultODE:
%
% ```matlab
% sol = net.simulate("fault", Format="struct");
% plot(sol.t, sol.a_Bus{1}.a_Component{1}.x.omega)
% ```
%
% See also Scenario, ResultODE, SolverODE, PowerNetwork.add_scenario, PowerNetwork.initialize, GUILDA.setting
%
% <@Group> Simulation
    arguments (Input)
        obj
        s_scenario (1,1) string {simulateFcn_mustBeScenarioOf(obj, s_scenario)}  % Tag of the scenario to run (net.add_scenario).
        opt.Time (1,2) double {mustBeSimulationTime}              % [s] Simulation time [t0, tend] of this call. Default: the Time of the scenario.
        opt.Solver (1,1) string {mustBeMember(opt.Solver, ["ode15s","ode23t"])} = GUILDA.config("TimeSimulation", "Solver")  % Solver of the MATLAB ode object.
        opt.Tolerance (1,1) double {mustBeInRange(opt.Tolerance, 1e-15, 1e-3)} = GUILDA.config("TimeSimulation", "Tolerance")  % Relative error tolerance.
        opt.AbsoluteTolerance (1,1) double {mustBeInRange(opt.AbsoluteTolerance, 1e-15, 1e-3)} = GUILDA.config("TimeSimulation", "AbsoluteTolerance")  % Absolute error tolerance.
        opt.MaxStep (1,1) double {mustBePositiveOrNaN} = GUILDA.config("TimeSimulation", "MaxStep")  % [s] Largest step of the solver; NaN for the solver default.
        opt.InitialStep (1,1) double {mustBePositiveOrNaN} = GUILDA.config("TimeSimulation", "InitialStep")  % [s] First step of each phase; NaN for the solver default.
        opt.SeparateComplexParts (1,1) logical = GUILDA.config("TimeSimulation", "SeparateComplexParts")  % SeparateComplexParts of the ode object (true: "on", false: "off").
        opt.SampleTime (1,1) double {simulateFcn_mustBeNonnegativeOrNaN} = GUILDA.config("TimeSimulation", "SampleTime")  % [s] Interval of the recorded times from the start time (with the start and end of each phase; the progress display does not move during a phase); NaN or 0 for the solver steps.
        opt.StopOnOutOfStep (1,1) logical = GUILDA.config("TimeSimulation", "StopOnOutOfStep")  % Stop the run when the internal angle of a generator from its terminal bus, or the angle across a branch, reaches StopAngle (flag 2).
        opt.StopAngle (1,1) double {mustBeInRange(opt.StopAngle, 0, 180, "exclude-lower")} = GUILDA.config("TimeSimulation", "StopAngle")  % [deg] Threshold of StopOnOutOfStep (0 < StopAngle <= 180).
        opt.StopOnFrequency (1,1) logical = GUILDA.config("TimeSimulation", "StopOnFrequency")  % Stop the run when the speed deviation |omega| of a generator reaches StopFrequency (flag 4).
        opt.StopFrequency (1,1) double {mustBePositive} = GUILDA.config("TimeSimulation", "StopFrequency")  % [pu] Threshold of StopOnFrequency (deviation from the network frequency).
        opt.Regularization (1,1) {simulateFcn_mustBeRegularization} = GUILDA.config("TimeSimulation", "Regularization")  % Network equations: false algebraic, true regularized by RegularizationTime, "auto" regularized from where the solver fails (voltage collapse, flag 3).
        opt.RegularizationTime (1,1) double {mustBeInRange(opt.RegularizationTime, 1e-6, 1e-1)} = GUILDA.config("TimeSimulation", "RegularizationTime")  % [s] Time constant of the regularized network equations.
        opt.StopOnVoltageCollapse (1,1) logical = GUILDA.config("TimeSimulation", "StopOnVoltageCollapse")  % Stop a regularized run when a bus voltage falls below StopVoltage (flag 3); false: no voltage judgement ("auto" is then false).
        opt.StopVoltage (1,1) double {mustBeInRange(opt.StopVoltage, 0, 1, "exclude-upper")} = GUILDA.config("TimeSimulation", "StopVoltage")  % [pu] Threshold of StopOnVoltageCollapse.
        opt.TimeLimit (1,1) double {mustBePositive} = GUILDA.config("TimeSimulation", "TimeLimit")  % [s] Wall-clock limit of the whole run; Inf for none.
        opt.Progress {mustBeProgress} = GUILDA.config("TimeSimulation", "Progress")  % "dialog", "disp" or "none" (true: "dialog", false: "none").
        opt.Verbose (1,1) logical = GUILDA.config("TimeSimulation", "Verbose")  % Print the phases and the outcome.
        opt.PlotFcn = GUILDA.config("TimeSimulation", "PlotFcn")  % Live display during the run: "none" (checked by tools.check_plotfcn; draw the result with result.plot_trajectory()).
        opt.Format (1,1) string {mustBeMember(opt.Format, ["GUILDAorigin","struct"])} = "GUILDAorigin"  % Form of the first output.
    end
    arguments (Output)
        result  % Trajectories: ResultODE (Format "GUILDAorigin"; result.odeResults) or a struct that mirrors the model hierarchy, with tables (Format "struct").
        flag    % 1 completed, 2 stopped by StopOnOutOfStep, 3 stopped as a voltage collapse (StopOnVoltageCollapse), 4 stopped by StopOnFrequency, 0 stopped by TimeLimit, -1 stopped by the solver.
        output  % Details: message, tEnd, phases, nPhases, nPhasesDone, isSparse, exception, outOfStep.
    end

    t0 = tic;
    sc = obj.a_Scenario{string(cellfun(@(s) s.s_tag, obj.a_Scenario, 'UniformOutput', false)) == s_scenario};
    time = sc.Time;
    if isfield(opt, "Time")
        time = opt.Time;
    end
    % The options of the call (with the defaults of GUILDA.setting) go to the solver as they
    % are; Progress true/false of the call as its mode, PlotFcn checked once
    sct_options = rmfield(opt, intersect(["Time","Format"], string(fieldnames(opt))));
    if islogical(opt.Progress) || isnumeric(opt.Progress)
        sv_mode = ["none", "dialog"];
        sct_options.Progress = sv_mode(1 + logical(opt.Progress));
    end
    sct_options.PlotFcn = tools.check_plotfcn(opt.PlotFcn, "simulate");
    sct_options.Regularization = string(opt.Regularization);

    % The progress display starts before the data of the run is built and goes to the
    % solver; it closes at the end or on an error. Stages: preparing the data (not
    % measured), the integration (the time reached, SolverODE.solve) and the result
    prog   = ProgressGUILDA(sct_options.Progress, "Time simulation", time, sct_options.TimeLimit, ...
                            Stages=["Preparing", "Integration", "Building the result"], Weights=[0.1, 0.8, 0.1]);
    c_prog = onCleanup(@() delete(prog));
    prog.set_stage(1, "Building the data of the scenario """ + s_scenario + """");

    [sct_dae, sct_event, rv_x0, tab_phase] = obj.build_simulation_data(s_scenario, time);
    sct_dae.sct_stop = simulateFcn_stop_condition(obj, sct_dae, sct_options);
    if sct_options.Verbose
        simulateFcn_print_phases(tab_phase);
    end
    sct_solve = sct_options;
    sct_solve.Progress = prog;
    prog.set_stage(2, sprintf("t = %.2f s / %.2f s", time(1), time(end)));
    [sct_sol, flag, output] = obj.solver_ODE.solve(sct_dae, sct_event, rv_x0, sct_solve);
    prog.set_stage(3);
    output.phases = tab_phase;
    output = orderfields(output, ["tEnd", "nPhases", "nPhasesDone", "phases", "isSparse", "exception", "outOfStep", "message"]);

    if opt.Format == "struct"
        result = simulateFcn_struct_result(sct_sol, sct_dae, sct_event, tab_phase, s_scenario);
    else
        result = ResultODE(sct_sol, sct_dae, struct(obj, false), struct("solver", obj.solver_ODE, ...
                           "options", sct_options, "flag", flag, "output", output, "elapsed", t0));
    end
    delete(c_prog);

    if flag ~= 1 && flag ~= 2         % flag 2: the stop asked by StopOnOutOfStep
        show_msg("warning", "GUILDA:PowerNetwork:SimulationIncomplete", string(flag), output.message);
    end
end

