function tab = get_trajectory(obj, Quantity, opt)
% Get a trajectory of the buses or components as a table.
%
% Returns the values of one quantity against time, one column per owner: for the buses,
% the voltage magnitude (Vabs), the voltage angle (Vangle) or the power P / Q injected by
% the components; for the components, a state, an input or an output given by its name
% (e.g. omega, delta, Vfield), with one column per component of the selected buses that
% has it. plot_trajectory draws the same columns.
%
% The result is a table (not a timetable: at a phase boundary the time appears twice, see
% ResultODE) with the column t [s] first, then one column per owner named by its tag (the
% bus tag, or the full component tag), in the order of Bus and of the components of each
% bus. tab.Properties.Description names the quantity and VariableUnits holds the units.
% The values are computed in this order: the reference (Reference), the deviation from
% the first time (Deviation), the unit (Unit), then the times are chosen (Time).
%
% - Bus: the buses (for a component quantity, the buses of the components); "all" for
%   every bus.
% - Owner: the owners to keep, bus tags for a bus quantity or component tags for a
%   component quantity; "all" for every owner of the selected buses. With
%   Reference="COI" the column COI is always added, and Owner="COI" keeps it alone.
% - Reference: the values relative to a reference. "none" (default) returns the values as
%   simulated. For delta and Vangle the reference is a rotor angle delta, as in
%   judge_out_of_step, and Vangle relative to it is wrapped to (-pi, pi]; for another
%   component quantity it is the same quantity of the reference. Vabs, P and Q take no
%   reference. The reference is computed from all the components of the result, also
%   those that Bus and Owner leave out.
%   - "COI": the center of inertia (the mean weighted by the dynamics parameter M of the
%     network snapshot), and a last column COI with the center itself (tab.B001 + tab.COI
%     is the value of B001). The states and inputs of a tripped unit are NaN while it is
%     tripped: at those times the unit is left out of the center (the weights of the other
%     units are renormalized) and its own column stays NaN. COI is NaN at a time when every
%     unit is NaN. Each unit needs M.
%   - "slack": the first component on the slack bus that has the quantity (delta for
%     delta and Vangle), as judge_out_of_step(Reference="slack"). No column is added: the
%     column of the reference is zero.
%   - a component tag (e.g. "B001SG1"): that component, which must have the quantity
%     (delta for delta and Vangle). No column is added.
% - Deviation=true: subtracts the value at the first time of the result (t = 0 for a run
%   from 0) from each column, after the reference (Vangle is wrapped again).
% - Unit: the unit of the values; "" (default) is the default unit of the quantity.
%   delta and Vangle take "rad" (default) or "deg", omega takes "pu" (default) or "Hz".
%   omega is the frequency deviation in pu of the base frequency f0 of the network
%   (tab_parameter.base.Hz of the snapshot), so "Hz" gives the frequency f0*(1 + omega),
%   or the frequency deviation f0*omega with Deviation=true. Vabs, P and Q take "pu" only,
%   another component quantity only "" (its values as simulated).
% - Time: the times to return. [t0 t1] (default [-Inf Inf]) keeps the rows with
%   t0 <= t <= t1. "end" returns the last row. A scalar t returns one row interpolated
%   linearly at t, which must be within the simulated time. At a phase boundary (an event
%   time, where t appears twice) a scalar t returns the value after the event, the second
%   of the two rows (the right limit).
%
% <@Examples>
% ```matlab
% res = net.simulate("fault");
% tab = res.get_trajectory("omega");                    % t, B001SG1, B002SG1, ...
% plot(tab.t, tab{:, 2:end});
% tab = res.get_trajectory("delta", Reference="COI");   % angles from the center of inertia, and COI
% tab = res.get_trajectory("Vabs", Bus=["B004", "B005"]);
% tab = res.get_trajectory("Vfield", Owner="B001SG1");
% tab = res.get_trajectory("delta", Reference="slack", Unit="deg");    % from the slack generator, in degrees
% tab = res.get_trajectory("delta", Reference="B001SG1");              % from a given generator
% tab = res.get_trajectory("omega", Reference="COI", Unit="Hz");       % tab.COI: frequency of the center [Hz]
% tab = res.get_trajectory("omega", Reference="COI", Owner="COI");     % t and COI only
% tab = res.get_trajectory("Pmech", Deviation=true);                   % change from the first time
% tab = res.get_trajectory("omega", Time=[1 2]);                       % the rows with 1 <= t <= 2
% tab = res.get_trajectory("omega", Time="end");                       % the last row
% tab = res.get_trajectory("omega", Time=1.5);                         % one row at t = 1.5
% ```
%
% See also ResultODE.plot_trajectory, ResultODE.get_norm, ResultODE.judge_out_of_step, ResultODE.get_point
    arguments (Input)
        obj
        Quantity (1,1) string = "Vabs"     % "Vabs", "Vangle", "P", "Q", or a state, input or output name of the components.
        opt.Bus       {mustBeText} = "all"  % Tags of the buses (for a component quantity: the buses of the components); "all" for every bus.
        opt.Owner     {mustBeText} = "all"  % Tags of the owners to keep (buses or components); "all" for every owner.
        opt.Reference (1,1) string = "none" % "none", "COI" (with a column COI), "slack", or the tag of a component.
        opt.Deviation (1,1) logical = false % Subtract the value at the first time, after the reference.
        opt.Unit      (1,1) string = ""     % "" for the default unit; "rad" | "deg" for delta and Vangle, "pu" | "Hz" for omega.
        opt.Time      {mustBeA(opt.Time, ["double", "string", "char"])} = [-Inf Inf]  % [s] [t0 t1] for an interval, a scalar for one interpolated row, or "end" for the last row.
    end
    arguments (Output)
        tab table  % Column t [s], then one column per owner named by its tag (and COI with Reference="COI").
    end
    sv_bus = unique(string(opt.Bus(:)), "stable");
    if isequal(sv_bus, "all")
        sv_bus = obj.sv_bus;
    end
    [lv_found, iv_bus] = ismember(sv_bus, obj.sv_bus);
    if ~all(lv_found)
        error(msg("GUILDA:ResultODE:UnknownBus", char(join(sv_bus(~lv_found), ", "))));
    end

    s_q = Quantity;
    l_bus = ismember(s_q, ["Vabs","Vangle","P","Q"]);
    if l_bus
        tab_var = obj.tab_variable;
        rm_value = zeros(numel(obj.rv_t), numel(iv_bus));
        for k = 1:numel(iv_bus)
            i = iv_bus(k);
            cv_V = obj.rm_variable(:, tab_var.Kind == "Vre" & tab_var.Bus == obj.sv_bus(i)) ...
                 + 1j*obj.rm_variable(:, tab_var.Kind == "Vim" & tab_var.Bus == obj.sv_bus(i));
            cv_I = obj.rm_I(:, 2*i-1) + 1j*obj.rm_I(:, 2*i);      % injected current, P + jQ = V conj(I)
            switch s_q
                case "Vabs";    rm_value(:,k) = abs(cv_V);
                case "Vangle";  rm_value(:,k) = angle(cv_V);
                case "P";       rm_value(:,k) = real(cv_V).*real(cv_I) + imag(cv_V).*imag(cv_I);
                case "Q";       rm_value(:,k) = imag(cv_V).*real(cv_I) - real(cv_V).*imag(cv_I);
            end
        end
        sv_tag = obj.sv_bus(iv_bus);
    else
        sv_comp = vertcat(strings(0,1), obj.c_component{iv_bus});
        [rm_value, sv_tag] = component_values(obj, s_q, sv_comp);
    end
    if isempty(sv_tag)
        error(msg("GUILDA:ResultODE:UnknownQuantity", char(s_q)));
    end

    sv_owner = unique(string(opt.Owner(:)), "stable");
    if strcmpi(opt.Reference, "COI")
        sv_owner = sv_owner(sv_owner ~= "COI" | ismember("COI", sv_tag));   % the column COI comes with the reference
    end
    if ~isequal(sv_owner, "all")
        lv_known = ismember(sv_owner, sv_tag);
        if ~all(lv_known)
            error(msg("GUILDA:ResultODE:UnknownOwner", char(join(sv_owner(~lv_known), ", ")), char(s_q), char(join(sv_tag, ", "))));
        end
        lv_keep  = ismember(sv_tag, sv_owner);
        rm_value = rm_value(:, lv_keep);
        sv_tag   = sv_tag(lv_keep);
    end

    % Reference: the center of inertia, the slack generator or a component
    s_description = s_q;
    s_ref = opt.Reference;
    if ismember(lower(s_ref), ["none", "coi", "slack"])
        s_ref = lower(s_ref);
    end
    l_angle = ismember(s_q, ["delta","Vangle"]);
    if s_ref ~= "none"
        if l_bus && s_q ~= "Vangle"
            if s_ref == "coi"
                error(msg("GUILDA:ResultODE:NoCenterOfInertia", char(s_q)));
            end
            error(msg("GUILDA:ResultODE:NoTrajectoryReference", char(opt.Reference), char(s_q)));
        end
        s_center = s_q;
        if l_angle
            s_center = "delta";
        end
        sv_all = vertcat(strings(0,1), obj.c_component{:});
        [rm_all, sv_unit] = component_values(obj, s_center, sv_all);
        if isempty(sv_unit) && s_ref == "coi"
            error(msg("GUILDA:ResultODE:NoCenterOfInertia", char(s_q)));
        end
        switch s_ref
            case "coi"
                rv_ref = center_of_inertia(obj, rm_all, sv_unit, "GUILDA:ResultODE:TrajectoryNoInertia");
                s_description = s_q + " relative to the center of inertia (COI: the center)";
            case "slack"
                sv_busOf = repelem(obj.sv_bus, cellfun(@numel, obj.c_component));
                [~, iv_of] = ismember(sv_unit, sv_all);
                a_bus = obj.sct_network.a_Bus;
                lv_slack = cellfun(@(b) b.l_isSlack, a_bus);
                sv_slack = string(cellfun(@(b) b.s_tag, a_bus(lv_slack), 'UniformOutput', false));
                i_ref = find(ismember(sv_busOf(iv_of), sv_slack), 1);
                if isempty(i_ref)
                    error(msg("GUILDA:ResultODE:NoSlackTrajectory", char(join(sv_slack, ", ")), char(s_center)));
                end
                rv_ref = rm_all(:, i_ref);
                s_description = s_q + " relative to " + sv_unit(i_ref) + " (the slack generator)";
            otherwise
                i_ref = find(sv_unit == s_ref, 1);
                if isempty(i_ref)
                    error(msg("GUILDA:ResultODE:UnknownTrajectoryReference", char(s_ref), char(s_center), char(join(sv_unit, ", "))));
                end
                rv_ref = rm_all(:, i_ref);
                s_description = s_q + " relative to " + s_ref;
        end
        rm_value = rm_value - rv_ref;
        if s_q == "Vangle"
            rm_value = angle(exp(1j*rm_value));
        end
        if s_ref == "coi"
            rm_value = [rm_value, rv_ref];
            sv_tag   = [sv_tag; "COI"];
        end
    end

    % Deviation from the first time
    if opt.Deviation && ~isempty(rm_value)
        rm_value = rm_value - rm_value(1, :);
        if s_q == "Vangle"
            rm_value = angle(exp(1j*rm_value));
        end
        s_description = s_description + ", deviation from t = " + string(obj.rv_t(1));
    end

    % Unit
    sv_default = dictionary(["Vabs","Vangle","P","Q","delta","omega"], ["pu","rad","pu","pu","rad","pu"]);
    s_default = "";
    if isKey(sv_default, s_q)
        s_default = sv_default(s_q);
    end
    s_unit = opt.Unit;
    if s_unit == ""
        s_unit = s_default;
    end
    if l_angle && s_unit == "deg"
        rm_value = rm_value*180/pi;
    elseif s_q == "omega" && s_unit == "Hz"
        r_f0 = obj.sct_network.tab_parameter.base.Hz;
        rm_value = r_f0*(~opt.Deviation + rm_value);
    elseif s_unit ~= s_default
        sv_allowed = s_default;
        if l_angle
            sv_allowed = ["rad", "deg"];
        elseif s_q == "omega"
            sv_allowed = ["pu", "Hz"];
        end
        error(msg("GUILDA:ResultODE:TrajectoryUnit", char(opt.Unit), char(s_q), char(join("""" + sv_allowed + """", ", "))));
    end

    % Times: an interval, the last row, or one row interpolated at t
    rv_t = obj.rv_t;
    time = opt.Time;
    if isstring(time) || ischar(time)
        if ~isequal(string(time), "end")
            error(msg("GUILDA:ResultODE:TrajectoryTime"));
        end
        iv_row = find(true(size(rv_t)), 1, "last");      % none without times
        rv_t = rv_t(iv_row);
        rm_value = rm_value(iv_row, :);
    elseif isscalar(time)
        if isempty(rv_t) || ~(time >= rv_t(1) && time <= rv_t(end))
            error(msg("GUILDA:ResultODE:PointTime", num2str(time), num2str(min([rv_t; NaN])), num2str(max([rv_t; NaN]))));
        end
        k = find(rv_t <= time, 1, "last");      % the last of two rows at an event time: the right limit
        if rv_t(k) == time
            rm_value = rm_value(k, :);
        else
            r_w = (time - rv_t(k))/(rv_t(k+1) - rv_t(k));
            rm_value = (1 - r_w)*rm_value(k, :) + r_w*rm_value(k+1, :);
        end
        rv_t = time;
    elseif isequal(size(time), [1 2]) && ~any(isnan(time)) && time(1) <= time(2)
        lv_row = rv_t >= time(1) & rv_t <= time(2);
        rv_t = rv_t(lv_row);
        rm_value = rm_value(lv_row, :);
    else
        error(msg("GUILDA:ResultODE:TrajectoryTime"));
    end

    tab = array2table([rv_t, rm_value], "VariableNames", ["t"; sv_tag]);
    tab.Properties.Description   = s_description;
    tab.Properties.VariableUnits = ["s", repmat(s_unit, 1, numel(sv_tag))];
end


function [rm_value, sv_tag] = component_values(obj, s_q, sv_comp)
% The state, input or output s_q of the components sv_comp that have it (the first of x,
% u, y of the component's own rows; not of its controllers)
    tab = obj.tab_variable;
    tab_y = obj.tab_output;
    n_t = numel(obj.rv_t);
    rm_value = zeros(n_t, 0);
    sv_tag = strings(0,1);
    for k = 1:numel(sv_comp)
        i_col = find(ismember(tab.Kind, ["x","u"]) & tab.Owner == sv_comp(k) & tab.Name == s_q, 1);
        if ~isempty(i_col)
            rm_value(:, end+1) = obj.rm_variable(:, i_col);   %#ok<AGROW>
        else
            i_col = find(tab_y.Kind == "y" & tab_y.Owner == sv_comp(k) & tab_y.Name == s_q, 1);
            if isempty(i_col)
                continue
            end
            rm_value(:, end+1) = obj.rm_output(:, i_col);     %#ok<AGROW>
        end
        sv_tag(end+1, 1) = sv_comp(k);                        %#ok<AGROW>
    end
end
