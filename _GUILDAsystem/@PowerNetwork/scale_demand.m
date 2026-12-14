function scale_demand(obj, Factor, opt)
% Scale the power-flow settings of the selected components to Factor times their base values.
%
% Class, Key and Owner select the components as in get_parameter: the components of these
% classes or their subclasses (isa), of these model keys, and below the element with the
% tag Owner, all given conditions together. Without any of them, the selection is the
% loads, the induction motors and the synchronous generators,
% Class=["component.load.abstract", "component.motor.abstract",
% "component.generator.abstract"]. Other components (inverters, sources, ...) are scaled
% only when a selector selects them, e.g. Class="component.GFMInverter.abstract" or
% Key="gfm-vsg-classical". Only components are selected: the buses, branches and
% controllers that match are left out. No component that matches stops with
% GUILDA:PowerNetwork:ScaleDemandNoComponent, and an Owner that is not a tag with
% GUILDA:PowerNetwork:ElementNotFound.
%
% Writes tab_parameter.powerflow of the selected components: P and Q of a load
% (component.load.abstract) or an induction motor (component.motor.abstract), and P of any
% other component, become Factor times their base. Every selected load and motor is
% scaled, on any bus; the other components on the slack bus
% (its generators, ...) are always left out, so that the slack bus takes the rest of the
% change. A selected component whose powerflow parameters have no P (for
% a load or a motor: no P or Q) stops with GUILDA:PowerNetwork:ScaleDemandNoP before anything is
% written.
%
% Factor is relative to the base, not to the present values: scale_demand(1.2) then
% scale_demand(1.5) gives 1.5 times the base, and scale_demand(1) restores it. The base is
% kept per component: a component is captured (its P, and Q for a load or a motor) at the first call
% that selects it, and a later call with another selection captures only the components
% that are not yet in the base and leaves the components it does not select unchanged.
% The base is kept in the network (not exported) until one of these edits clears it for
% all the components, so that the next call captures the values of that moment as the new
% base:
%
% - an edit of the powerflow parameters of any component other than by scale_demand
%   (writing tab_parameter.powerflow, set_parameter, ...);
% - a component connected, replaced or removed, a bus added or removed, or another
%   slack bus.
%
% Each changed value is an edit of the component (as set_parameter does), which makes
% the power flow stale: run net.initialize() before the dynamic analyses.
%
% <@Examples>
% ```matlab
% net = network.IEEE9bus();
% net.scale_demand(1.2);                                 % loads, motors and non-slack generators x1.2 of the base
% net.scale_demand(1.5);                                 % x1.5 of the base (not x1.8)
% net.scale_demand(1.1, Class="component.load.abstract"); % loads x1.1, the generators stay at x1.5
% net.scale_demand(2, Key="gen-1axis");                  % the non-slack gen-1axis generators x2
% net.scale_demand(0.9, Owner="B005");                   % the components on the bus B005
% net.scale_demand(1);                                   % loads, motors and generators back to the base
% ```
%
% See also PowerNetwork.set_parameter, PowerNetwork.get_parameter
%
% <@Group> Model building
    arguments (Input)
        obj
        Factor (1,1) double {mustBeNonnegative, mustBeFinite}  % Factor on the base values, e.g. 1.2 for 120 %.
        opt.Class (1,:) string = strings(1,0)  % Scale the components of these classes or their subclasses (isa), e.g. Class="component.load.abstract" (no selector: loads, induction motors and generators).
        opt.Key   (1,:) string = strings(1,0)  % Scale the components of these model keys, e.g. Key="gfm-vsg-classical" (no selector: loads, induction motors and generators).
        opt.Owner (1,1) string = ""            % Scale the components below the element with this tag, e.g. Owner="B005" ("": all).
    end
    if isempty(opt.Class) && isempty(opt.Key) && opt.Owner == ""
        opt.Class = ["component.load.abstract", "component.motor.abstract", "component.generator.abstract"];
    end
    % the selection, as in get_parameter, among the components
    [c_elem, sv_kind, sv_parent, sv_bus] = element_list(obj);
    sv_tag  = string(cellfun(@(e) e.s_tag, c_elem, "UniformOutput", false));
    lv_keep = sv_kind == "component";
    if opt.Owner ~= ""
        lv_keep = lv_keep & elements_below(obj, sv_tag, sv_parent, opt.Owner);
    end
    if ~isempty(opt.Key)
        lv_keep = lv_keep & cellfun(@(e) isprop(e, "key") && ismember(string(e.key), opt.Key), c_elem);
    end
    if ~isempty(opt.Class)
        lv_keep = lv_keep & cellfun(@(e) any(arrayfun(@(s) isa(e, s), opt.Class)), c_elem);
    end
    if ~any(lv_keep)
        error(msg("GUILDA:PowerNetwork:ScaleDemandNoComponent", char(obj.s_tag)))
    end
    sv_slack = string(cellfun(@(b) b.s_tag, obj.a_Bus(cellfun(@(b) b.l_isSlack, obj.a_Bus)), "UniformOutput", false));
    lv_keep  = lv_keep & (~ismember(sv_bus, sv_slack) | cellfun(@(e) isa(e, "component.load.abstract") || isa(e, "component.motor.abstract"), c_elem));

    % the base of the components not yet in it, every component checked before any write
    tab_base = obj.tab_demandBase;
    sv_known = string(tab_base.Properties.RowNames);
    sv_sel = sv_tag(lv_keep);
    a_sel  = c_elem(lv_keep);
    sv_new = strings(0,1);  rv_P = zeros(0,1);  rv_Q = zeros(0,1);  lv_load = false(0,1);
    for i = 1:numel(a_sel)
        comp   = a_sel{i};
        l_load = isa(comp, "component.load.abstract") || isa(comp, "component.motor.abstract");
        tab_pf = comp.tab_parameter.powerflow;
        sv_need = "P";
        if l_load
            sv_need = ["P","Q"];
        end
        sv_miss = setdiff(sv_need, string(tab_pf.Properties.VariableNames), "stable");
        if ~isempty(sv_miss)
            error(msg("GUILDA:PowerNetwork:ScaleDemandNoP", char(sv_sel(i)), class(comp), char(strjoin(sv_miss, ", "))))
        end
        if ~ismember(sv_sel(i), sv_known)
            sv_new(end+1,1)  = sv_sel(i);   %#ok<AGROW>
            rv_P(end+1,1)    = tab_pf.P;    %#ok<AGROW>
            rv_Q(end+1,1)    = NaN;         %#ok<AGROW>
            if l_load
                rv_Q(end) = tab_pf.Q;
            end
            lv_load(end+1,1) = l_load;      %#ok<AGROW>
        end
    end
    tab_new = table(rv_P, rv_Q, lv_load, 'VariableNames', ["P","Q","Load"], 'RowNames', sv_new);
    if isempty(sv_known)
        tab_base = tab_new;
    else
        tab_base = [tab_base; tab_new];
    end

    % the writes: P, Q of the selected loads and motors and P of the other selected components
    tab_sel  = tab_base(sv_sel, :);
    tab_load = tab_sel(tab_sel.Load, ["P","Q"]);
    if height(tab_load) > 0
        tab_load{:, :} = Factor * tab_load{:, :};
        obj.set_parameter("powerflow", tab_load);
    end
    tab_P = tab_sel(~tab_sel.Load, "P");
    if height(tab_P) > 0
        tab_P.P = Factor * tab_P.P;
        obj.set_parameter("powerflow", tab_P);
    end
    % after the writes, whose edits clear the stored base
    obj.tab_demandBase = tab_base;
end
