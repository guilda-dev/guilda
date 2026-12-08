function scale_demand(obj, Factor, opt)
% Scale the power-flow settings of all loads, and of the generators, to Factor times their base values.
%
% Writes tab_parameter.powerflow of the components: P and Q of every load
% (component.load.abstract) become Factor times their base, and with Generator=true the
% P of every synchronous generator (component.generator.abstract) that is not on the
% slack bus as well, so that the generators take the change instead of the slack bus.
% With Generator=false the generators are not written. Other components (inverters,
% sources) are not written.
%
% Factor is relative to the base, not to the present values: scale_demand(1.2) then
% scale_demand(1.5) gives 1.5 times the base, and scale_demand(1) restores it. The base
% is captured at the first call: the P, Q of the loads and the P of the non-slack
% generators at that moment. It is kept in the network (not exported) until one of
% these edits clears it, so that the next call captures the values of that moment as
% the new base:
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
% net.scale_demand(1.2);                  % loads and non-slack generators x1.2 of the base
% net.scale_demand(1.5);                  % x1.5 of the base (not x1.8)
% net.scale_demand(1.1, Generator=false); % loads x1.1, the slack bus takes the change
% net.scale_demand(1);                    % back to the base
% ```
%
% See also PowerNetwork.set_parameter, PowerNetwork.get_parameter
%
% <@Group> Model building
    arguments (Input)
        obj
        Factor (1,1) double {mustBeNonnegative, mustBeFinite}  % Factor on the base values, e.g. 1.2 for 120 %.
        opt.Generator (1,1) logical = true  % Also scale the P of the generators that are not on the slack bus.
    end
    tab_base = obj.tab_demandBase;
    if height(tab_base) == 0
        % the base: P, Q of the loads and P of the non-slack generators at this moment
        sv_tag = strings(0,1);  rv_P = zeros(0,1);  rv_Q = zeros(0,1);  lv_gen = false(0,1);
        for i = 1:numel(obj.a_Bus)
            bus = obj.a_Bus{i};
            for j = 1:numel(bus.a_Component)
                comp = bus.a_Component{j};
                l_load = isa(comp, "component.load.abstract");
                if l_load || (isa(comp, "component.generator.abstract") && ~bus.l_isSlack)
                    tab_pf = comp.tab_parameter.powerflow;
                    sv_tag(end+1,1) = comp.s_tag;   %#ok<AGROW>
                    rv_P(end+1,1)   = tab_pf.P;     %#ok<AGROW>
                    rv_Q(end+1,1)   = tab_pf.Q;     %#ok<AGROW>
                    lv_gen(end+1,1) = ~l_load;      %#ok<AGROW>
                end
            end
        end
        tab_base = table(rv_P, rv_Q, lv_gen, 'VariableNames', ["P","Q","Generator"], 'RowNames', sv_tag);
    end
    tab_load = tab_base(~tab_base.Generator, ["P","Q"]);
    tab_load{:, :} = Factor * tab_load{:, :};
    obj.set_parameter("powerflow", tab_load);
    if opt.Generator
        tab_gen = tab_base(tab_base.Generator, "P");
        tab_gen.P = Factor * tab_gen.P;
        obj.set_parameter("powerflow", tab_gen);
    end
    % after the writes, whose edits clear the stored base
    obj.tab_demandBase = tab_base;
end
