function a_con = add_local_controller(obj, sv_comp, Key, opt)
% Attach a local controller of the same model key to each of several components.
%
% Calls Component.add_local_controller(Key, parameter=...) on each component named in
% sv_comp, in that order, so the role of the controller class decides its slot and what
% it replaces, as there (e.g. a new AVR replaces the attached one and takes its PSS).
% `parameter` is a struct or a one-row table for all the components, or a table with one
% row per component (row i for sv_comp(i)).
% Every tag is checked before anything changes: a tag that is not a component stops with
% GUILDA:PowerNetwork:NotComponent, and a table of another height with
% GUILDA:PowerNetwork:ParameterRowCount. An error of Component.add_local_controller stops
% the loop; the components before it keep their new controller.
%
% <@Examples>
% ```matlab
% net = network.IEEE9bus();
% net.add_local_controller(["B001SG1","B002SG1","B003SG1"], "avr-ST1");
% net.add_local_controller(["B001SG1","B002SG1"], "pss-PSS1", parameter=struct(kpss=20));
% tab = table([20; 30], 'VariableNames', "kap");
% net.add_local_controller(["B001SG1","B002SG1"], "avr-ST1", parameter=tab);   % one row each
% ```
%
% See also Component.add_local_controller, PowerNetwork.remove_local_controller, PowerNetwork.replace_local_controller
%
% <@Group> Model building
    arguments (Input)
        obj
        sv_comp (1,:) string  % Tags of the components, e.g. ["B001SG1","B002SG1"].
        Key     (1,:) char {tools.mustBeKeyOf(Key, "LocalController")}  % Local controller model key, e.g. "avr-ST1" or "pss-PSS1".
        opt.parameter {mustBeA(opt.parameter, ["struct","table"])} = struct()  % Constructor parameters: a struct or one-row table for all, or a table with one row per component.
    end
    arguments (Output)
        a_con (:,1) cell  % Added LocalController objects, in the order of sv_comp.
    end
    c_comp = cell(numel(sv_comp), 1);
    for i = 1:numel(sv_comp)
        c_comp{i} = obj.get_element(sv_comp(i));
        if ~isa(c_comp{i}, "Component")
            error(msg("GUILDA:PowerNetwork:NotComponent", "add_local_controller", char(sv_comp(i)), class(c_comp{i})))
        end
    end
    l_rows = istable(opt.parameter) && height(opt.parameter) ~= 1;
    if l_rows && height(opt.parameter) ~= numel(sv_comp)
        error(msg("GUILDA:PowerNetwork:ParameterRowCount", "add_local_controller", height(opt.parameter), numel(sv_comp)))
    end
    a_con = cell(numel(sv_comp), 1);
    for i = 1:numel(sv_comp)
        para = opt.parameter;
        if l_rows
            para = para(i, :);
        end
        a_con{i} = c_comp{i}.add_local_controller(Key, parameter=para);
    end
end
