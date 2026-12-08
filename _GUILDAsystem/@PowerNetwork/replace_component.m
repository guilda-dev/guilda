function a_comp = replace_component(obj, sv_compTag, Key, parameter)
% Replace several components, each on its own bus, by components of one model.
%
% Finds the bus of each component named in sv_compTag and calls
% Bus.replace_component(tag, Key, parameter) there, in the order of sv_compTag. Each new
% component keeps the power-flow, operation, OPF and graph settings and the number of the
% one it replaces; the local controllers of the replaced one are dropped as there (with
% the warning GUILDA:Bus:ControllersDropped, except for the default Static ones). The
% replacements are "Topology" edits, so `net.initialize()` is needed before the dynamic
% analyses.
% `parameter` is the dynamic parameters of Bus.add_component: a table with one row per
% component (row i for sv_compTag(i)), or a one-row table, a struct or a string (a row of
% the bundled parameter.csv) for all of them; NaN uses the class defaults.
% Checked before anything changes: a tag that is not a component stops with
% GUILDA:PowerNetwork:NotComponent, and a table of another height with
% GUILDA:PowerNetwork:ParameterRowCount. An error of Bus.replace_component stops the
% loop; the components before it stay replaced.
%
% <@Examples>
% ```matlab
% net = network.IEEE9bus();
% net.replace_component("B003SG1", "gfl-static");
% vsg = struct(M=8, D=10, Xd=0.3, Xq=0.3, alpha=0);                  % the same for all
% net.replace_component(["B002SG1","B003GFL1"], "gfm-vsg-classical", vsg);
% tab = table([8; 12], [10; 10], [0.3; 0.3], [0.3; 0.3], [0; 0], ...
%     'VariableNames', ["M","D","Xd","Xq","alpha"]);                 % one row each
% net.replace_component(["B002GFM1","B003GFM1"], "gfm-vsg-classical", tab);
% ```
%
% See also Bus.replace_component, Bus.add_component, PowerNetwork.get_element
%
% <@Group> Model building
    arguments (Input)
        obj
        sv_compTag (1,:) string  % Tags of the components to replace, e.g. ["B001SG1","B002SG1"].
        Key        (1,:) char {tools.mustBeKeyOf(Key, "Component")}  % Component model key, e.g. "gfl-static" or "gfm-vsg-classical".
        parameter  = nan  % Dynamic parameters: a table with one row per component, or a one-row table, struct or string for all; NaN uses the class defaults.
    end
    arguments (Output)
        a_comp (:,1) cell  % New Component objects, in the order of sv_compTag.
    end
    a_bus = cell(numel(sv_compTag), 1);
    for i = 1:numel(sv_compTag)
        comp = obj.get_element(sv_compTag(i));
        if ~isa(comp, "Component")
            error(msg("GUILDA:PowerNetwork:NotComponent", "replace_component", char(sv_compTag(i)), class(comp)))
        end
        a_bus{i} = comp.a_Bus;
    end
    l_rows = istable(parameter) && height(parameter) ~= 1;
    if l_rows && height(parameter) ~= numel(sv_compTag)
        error(msg("GUILDA:PowerNetwork:ParameterRowCount", "replace_component", height(parameter), numel(sv_compTag)))
    end
    a_comp = cell(numel(sv_compTag), 1);
    for i = 1:numel(sv_compTag)
        para = parameter;
        if l_rows
            para = para(i, :);
        end
        a_comp{i} = a_bus{i}.replace_component(sv_compTag(i), Key, para);
    end
end
