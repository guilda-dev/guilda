function verdict = judge_out_of_step(obj, opt)
% Judge the result by the rotor angles: out of step beyond a threshold from a reference.
%
% The units judged are the components with the state
% delta (synchronous generators). A unit is out of step when the absolute value of its
% rotor angle relative to the reference exceeds Threshold (360 degrees) at any time of the
% result. The verdict is
%
% - "out-of-step" when a unit is out of step (also when the simulation stopped early after
%   that), or when the run was stopped by StopOnOutOfStep (result.flag = 2),
% - "incomplete" when no unit is out of step but the simulation did not reach its end
%   (result.flag is not 1 or 2: TimeLimit, a voltage collapse, StopOnFrequency or a stop of
%   the solver),
% - "stable" otherwise.
%
% The stop of StopOnOutOfStep (net.simulate) watches local angles (a generator from its
% terminal bus, the angle across a branch) up to StopAngle, not the angle from the
% reference: a run with flag = 2 is out of step whatever Reference and Threshold are. Its
% Time is the time of the stop (output.outOfStep.Time), or the first time beyond Threshold
% when that is earlier, and its Units include the unit of the stop (output.outOfStep.Unit:
% a component or a branch). Runs with another flag are judged from the trajectories only.
%
% The reference is the generator of the slack bus (Reference="slack", the default; the
% first component with delta on the slack bus of the network snapshot sct_network), the
% center of inertia of all the units (Reference="COI", weights the dynamics parameter M of
% the snapshot), or a unit given by its tag. The states of a tripped unit are NaN while it
% is tripped and do not count; they are left out of the center of inertia at those times.
% Only the result is read, so the judgment works after the network is edited or deleted.
% For another criterion, write a function of the result: v = my_judge(result).
%
% <@Examples>
% ```matlab
% result  = net.simulate("fault");
% verdict = result.judge_out_of_step();
% verdict = result.judge_out_of_step(Reference="COI", Threshold=180);
% verdict = result.judge_out_of_step(Reference="B003SG1");
%
% % A run stopped by StopOnOutOfStep (the default) is out of step at the time of the stop
% [result, flag] = net.simulate("fault");             % flag = 2 when a local angle reached StopAngle
% verdict = result.judge_out_of_step();               % verdict.Verdict = "out-of-step" when flag = 2
% verdict.Time, verdict.Units                         % result.output.outOfStep.Time and .Unit
% % A run to the end time judged from the trajectories only
% result  = net.simulate("fault", StopOnOutOfStep=false);
% verdict = result.judge_out_of_step();
% ```
%
% See also ResultODE
    arguments (Input)
        obj
        opt.Reference (1,1) string = "slack"               % "slack", "COI", or the tag of a unit with delta.
        opt.Threshold (1,1) double {mustBePositive} = 360  % [deg] Largest allowed absolute rotor angle relative to the reference.
    end
    arguments (Output)
        verdict struct  % Verdict ("stable" | "out-of-step" | "incomplete"), Time [s] (first time beyond Threshold or the time of a stop of StopOnOutOfStep, NaN when none), Units (tags of the units out of step, and the component or branch of a stop of StopOnOutOfStep), MaxAngle [deg] (largest absolute relative angle), Reference, Threshold.
    end
    tab   = obj.tab_variable;
    sv_cp = vertcat(strings(0,1), obj.c_component{:});
    lv_d  = tab.Kind == "x" & tab.Name == "delta" & ismember(tab.Owner, sv_cp);
    if ~any(lv_d)
        error(msg("GUILDA:ResultODE:NoRotorAngle"));
    end
    sv_unit = tab.Owner(lv_d);
    sv_bus  = tab.Bus(lv_d);
    m_delta = obj.rm_variable(:, lv_d);
    rv_t    = obj.rv_t;
    a_bus   = obj.sct_network.a_Bus;

    switch lower(opt.Reference)
        case "slack"
            lv_slack = cellfun(@(b) b.l_isSlack, a_bus);
            sv_slack = string(cellfun(@(b) b.s_tag, a_bus(lv_slack), 'UniformOutput', false));
            i_ref = find(ismember(sv_bus, sv_slack), 1);
            if isempty(i_ref)
                error(msg("GUILDA:ResultODE:NoSlackGenerator", char(join(sv_slack, ", ")), char(obj.s_network)));
            end
            rv_ref = m_delta(:, i_ref);
            s_ref = sv_unit(i_ref);
        case "coi"
            rv_ref = center_of_inertia(obj, m_delta, sv_unit, "GUILDA:ResultODE:NoInertia");
            s_ref = "COI";
        otherwise
            i_ref = find(sv_unit == opt.Reference, 1);
            if isempty(i_ref)
                error(msg("GUILDA:ResultODE:UnknownReference", char(opt.Reference), char(join(sv_unit, ", "))));
            end
            rv_ref = m_delta(:, i_ref);
            s_ref = sv_unit(i_ref);
    end

    m_rel  = abs(m_delta - rv_ref);
    r_lim  = opt.Threshold*pi/180;
    lm_out = m_rel > r_lim;
    lv_out = any(lm_out, 1);

    sv_out = sv_unit(lv_out(:));
    r_time = rv_t(find(any(lm_out, 2), 1));
    l_stop = isequal(obj.flag, 2);      % stopped by StopOnOutOfStep (a local angle reached StopAngle)
    if l_stop
        sct_st = struct([]);
        if isfield(obj.output, "outOfStep")
            sct_st = obj.output.outOfStep;
        end
        if ~isempty(sct_st)
            r_time = min([r_time; sct_st.Time]);
            sv_out = unique([sv_out; string(sct_st.Unit)], "stable");
        elseif isempty(r_time)
            r_time = max([rv_t; NaN]);  % the end of the result (NaN without time points)
        end
    end

    verdict = struct();
    if any(lv_out) || l_stop
        verdict.Verdict = "out-of-step";
        verdict.Time    = r_time;
    elseif ~isequal(obj.flag, 1)
        verdict.Verdict = "incomplete";
        verdict.Time    = NaN;
    else
        verdict.Verdict = "stable";
        verdict.Time    = NaN;
    end
    verdict.Units     = sv_out;
    verdict.MaxAngle  = max([m_rel(:); NaN], [], "omitnan")*180/pi;
    verdict.Reference = s_ref;
    verdict.Threshold = opt.Threshold;
end
