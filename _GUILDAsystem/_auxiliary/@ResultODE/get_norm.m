function tab = get_norm(obj, opt)
% Get the norm of a trajectory over time, one value per component.
%
% Takes the columns of get_trajectory(Quantity, Owner=Owner, Reference=Reference,
% Deviation=Deviation) on the interval Time and returns one row with one column per
% column of the trajectory (per component, and COI with Reference="COI"):
%
% - Norm="L2" (default): sqrt(trapz(t, x.^2)), the square root of the integral of x^2
%   over the interval by the trapezoidal rule. A time that appears twice (a phase
%   boundary, see ResultODE) adds an interval of zero length, so it adds nothing. When
%   the interval does not start or end at a time of the result, the value interpolated
%   there is added as its first or last point (at an event time: the value after the
%   event first, both at the end).
% - Norm="Linf": max(abs(x)), the largest absolute value on the interval.
%
% NaN values (a tripped unit) are left out: an interval with a NaN end adds nothing to
% L2. A column that is NaN on the whole interval gives NaN. omega is the frequency
% deviation from the equilibrium, so it can be used as it is; for another quantity use
% Deviation=true (the change from the first time) or a Reference.
%
% <@Examples>
% ```matlab
% res = net.simulate("fault");
% tab = res.get_norm();                                       % L2 norm of omega of every generator
% tab = res.get_norm(Quantity="omega", Norm="Linf", Time=[1 5]);
% tab = res.get_norm(Quantity="delta", Reference="COI", Owner="B002SG1");
% tab = res.get_norm(Quantity="Vabs", Deviation=true);        % change of |V| from the first time
% ```
%
% See also ResultODE.get_trajectory, ResultODE.plot_trajectory
    arguments (Input)
        obj
        opt.Quantity  (1,1) string = "omega"    % Quantity of get_trajectory: "Vabs", "Vangle", "P", "Q", or a state, input or output name of the components.
        opt.Owner     {mustBeText} = "all"      % Tags of the owners (buses or components, as get_trajectory); "all" for every owner.
        opt.Norm      (1,1) string {mustBeMember(opt.Norm, ["L2","Linf"])} = "L2"  % "L2": sqrt(trapz(t, x.^2)); "Linf": max(abs(x)).
        opt.Time      (1,2) double = [-Inf Inf] % [s] Interval [t0 t1]; [-Inf Inf] for all the times.
        opt.Reference (1,1) string = "none"     % "none", "COI", "slack", or the tag of a component (as get_trajectory).
        opt.Deviation (1,1) logical = false     % Subtract the value at the first time, after the reference (as get_trajectory).
    end
    arguments (Output)
        tab table  % One row, one column per column of the trajectory (named by its tag).
    end
    sct_arg = struct("Owner", opt.Owner, "Reference", opt.Reference, "Deviation", opt.Deviation);
    c_arg = namedargs2cell(sct_arg);
    tab_all = obj.get_trajectory(opt.Quantity, c_arg{:});
    rv_tAll = tab_all.t;
    r_t0 = opt.Time(1);
    r_t1 = opt.Time(2);
    if isempty(rv_tAll) || isnan(r_t0) || isnan(r_t1) || r_t0 > r_t1
        if ~isempty(rv_tAll)
            error(msg("GUILDA:ResultODE:TrajectoryTime"));
        end
        r_t0 = 0;
        r_t1 = -1;          % no times: an empty interval
    else
        r_t0 = max(r_t0, rv_tAll(1));
        r_t1 = min(r_t1, rv_tAll(end));
    end

    % The rows of the interval, with the interpolated ends that are not times of the result
    tab_in = tab_all(rv_tAll >= r_t0 & rv_tAll <= r_t1, :);
    if r_t0 <= r_t1 && ~any(rv_tAll == r_t0)
        tab_in = [obj.get_trajectory(opt.Quantity, c_arg{:}, Time=r_t0); tab_in];
    end
    if r_t0 < r_t1 && ~any(rv_tAll == r_t1)
        tab_in = [tab_in; obj.get_trajectory(opt.Quantity, c_arg{:}, Time=r_t1)];
    end
    rv_t = tab_in.t;
    rm_x = tab_in{:, 2:end};

    if isempty(rm_x)
        rv_norm = NaN(1, width(tab_in) - 1);
    elseif opt.Norm == "L2"
        rm_area = diff(rv_t).*(rm_x(1:end-1, :).^2 + rm_x(2:end, :).^2)/2;
        rv_norm = sqrt(sum(rm_area, 1, "omitnan"));
    else
        rv_norm = max(abs(rm_x), [], 1, "omitnan");
    end
    rv_norm(all(isnan(rm_x), 1)) = NaN;

    sv_tag = string(tab_all.Properties.VariableNames(2:end));
    tab = array2table(reshape(rv_norm, 1, []), "VariableNames", sv_tag);
    tab.Properties.Description = opt.Norm + " norm of " + tab_all.Properties.Description ...
        + " on t = [" + string(r_t0) + ", " + string(r_t1) + "]";
end
