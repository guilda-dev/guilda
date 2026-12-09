function ev = add_input(obj, unit, name, value, time, opt)
% Add values to inputs of components from t_start to t_end.
%
% Each unit gets its own EventInput, returned (one per unit, in the order of unit): change
% one with ev(k).edit and remove it with remove_event(ev(k).s_tag). Each gives one row in
% tab_input; several units share only the call. When adding one of them fails, none is
% added.
%
% The value is a constant or a time series:
%
% - Constant: one number per input, or one for all.
% - Time series: a matrix [t, v_1, ..., v_n] with one column per input, or a table with
%   the variables Time and the input names. t is the time since t_start [s]: finite,
%   strictly increasing and starting at 0. Method chooses the interpolation between the
%   points: "zoh" (hold the value until the next point), "foh" (linear, the default) or
%   "spline"; after the last point the last value is kept until t_end. A "zoh" series
%   with many points makes the simulation slower.
% - Several units: a value of these forms applies to every unit. A matrix with one row per
%   unit and one column per input (a column with one element per unit for one input)
%   gives each unit its own constants.
%
% Method given for a constant stops with GUILDA:EventInput:MethodWithoutSeries. Tag is ""
% (input<n> for every unit) or one tag per unit (GUILDA:Scenario:InputTagCountMismatch).
%
% <@Examples>
% ```matlab
% sc.add_input("B002SG1", ["Pmech"; "Vfield"], [0.05; 0.01], [1, 1.5]);   % constants
% sc.add_input("B002SG1", "Pmech", [0, 0; 2, 0.02], [1, 3]);               % ramp from t = 1 to 3
% sc.add_input("B002SG1", "Pmech", [0, 0.1; 1, 0], [1, 3], Method="zoh");  % 0.1 for 1 s, then 0
% ev = sc.add_input(sv_gen, "Vfield", 0.01, [1, 1.1]);                     % the same pulse on every generator in sv_gen
% sc.add_input(sv_load, "Pload", 0.03*tab_load.P, [1, Inf]);               % one value per load (a column)
% sc.add_input(["B002SG1"; "B003SG1"], "Pmech", 0.01, [1, 2], Tag=["g2"; "g3"]);   % one tag per unit
% ```
    arguments (Input)
        obj
        unit  (:,1) string {mustBeNonempty}         % Tags of the components.
        name  (:,1) string                          % Names of the inputs (e.g. "Pmech", "Vfield").
        value {mustBeA(value, ["double","table"])}  % Constants (one per input or one for all), a time series [t, v_1, ..., v_n] or table, or constants per unit (a row per unit, a column per input).
        time  (1,2) double                          % [s] [t_start, t_end] of the input.
        opt.Method (1,1) string {mustBeMember(opt.Method, ["zoh","foh","spline"])}  % Interpolation of a time series: "zoh", "foh" or "spline". Default: "foh".
        opt.Tag (:,1) string = ""                   % Tags of the inputs, one per unit; "" for input<n> (not Fault or Parallel followed by digits).
    end
    arguments (Output)
        ev EventInput  % The added events, one per unit (handles: edit them with ev(k).edit).
    end
    n_unit = numel(unit);
    if numel(opt.Tag) ~= n_unit && ~(isscalar(opt.Tag) && opt.Tag == "")
        error(msg("GUILDA:Scenario:InputTagCountMismatch", char(obj.s_tag), n_unit, numel(opt.Tag)));
    end
    sv_tag = opt.Tag;
    if isscalar(sv_tag)
        sv_tag = repmat(sv_tag, n_unit, 1);
    end
    c_opt = {};
    if isfield(opt, "Method")
        c_opt = {"Method", opt.Method};
    end
    l_perUnit = n_unit > 1 && isnumeric(value) && isequal(size(value), [n_unit, numel(name)]);
    ev = EventInput.empty(0, 1);
    for k = 1:n_unit
        v = value;
        if l_perUnit
            v = value(k, :).';
        end
        ev(k, 1) = EventInput(unit(k), name, v, time, c_opt{:}, Tag=sv_tag(k));
    end
    for k = 1:n_unit
        try
            obj.insert_event(ev(k), false);
        catch ME
            if k > 1
                obj.remove_event(reshape([ev(1:k-1).s_tag], [], 1));
            end
            rethrow(ME)
        end
    end
end
