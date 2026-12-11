function a_con = replace_local_controller(obj, sv_comp, opt)
% Replace the local controller of one role on each of several components by a controller of another model.
%
% On each component named in sv_comp, in that order: the controller in the slot `Role`
% ("avr", "pss" or "governor") is removed, as Component.remove_local_controller(Role=...)
% does, and the controller of the model key `Key` is attached with
% Component.add_local_controller(Key, parameter=...). Replacing the AVR also removes the
% PSS under it (add_local_controller alone would move it to the new AVR). A component
% without a controller of the role just gets the new one.
% The main use is the Static AVR in the place of an AVR and its PSS:
% `net.replace_local_controller(sv_gen, Role="avr", Key="avr-static")`.
% `parameter` is a struct or a one-row table for all the components, or a table with one
% row per component (row i for sv_comp(i)).
% Checked before anything changes: Role and Key are required
% (GUILDA:PowerNetwork:MissingOption), the role (s_role) of the class of Key must be Role
% (GUILDA:PowerNetwork:ControllerRoleMismatch), every tag must be a component
% (GUILDA:PowerNetwork:NotComponent) and a table must have one row or one per component
% (GUILDA:PowerNetwork:ParameterRowCount). An error of Component.add_local_controller
% stops the loop; the components before it keep their new controller.
%
% <@Examples>
% ```matlab
% net = network.IEEE9bus(LocalController=true);              % AVRs and PSSs
% sv_gen = ["B001SG1","B002SG1","B003SG1"];
% net.replace_local_controller(sv_gen, Role="avr", Key="avr-static");   % AVR and PSS out
% net.replace_local_controller("B001SG1", Role="governor", Key="gov-LPT1", parameter=struct(PLM=5));
% ```
%
% See also Component.add_local_controller, Component.remove_local_controller, PowerNetwork.add_local_controller, PowerNetwork.remove_local_controller
%
% <@Group> Model building
    arguments (Input)
        obj
        sv_comp  (1,:) string  % Tags of the components, e.g. ["B001SG1","B002SG1"].
        opt.Role (1,1) string {mustBeMember(opt.Role, ["avr","pss","governor"])}  % Slot of the controller to replace (required), e.g. Role="avr".
        opt.Key  (1,:) char {tools.mustBeKeyOf(opt.Key, "LocalController")}  % Model key of the new controller (required), with the role Role, e.g. Key="avr-static".
        opt.parameter {mustBeA(opt.parameter, ["struct","table"])} = struct()  % Constructor parameters: a struct or one-row table for all, or a table with one row per component.
    end
    arguments (Output)
        a_con (:,1) cell  % Added LocalController objects, in the order of sv_comp.
    end
    for s_name = ["Role", "Key"]
        if ~isfield(opt, s_name)
            error(msg("GUILDA:PowerNetwork:MissingOption", "replace_local_controller", char(s_name)))
        end
    end
    dic = GUILDA.keymap("LocalController");
    mc  = meta.class.fromName(dic(string(opt.Key)));
    s_keyRole = string(mc.PropertyList(string({mc.PropertyList.Name}) == "s_role").DefaultValue);
    if s_keyRole ~= opt.Role
        error(msg("GUILDA:PowerNetwork:ControllerRoleMismatch", char(opt.Key), char(s_keyRole), char(opt.Role)))
    end
    c_comp = cell(numel(sv_comp), 1);
    for i = 1:numel(sv_comp)
        c_comp{i} = obj.get_element(sv_comp(i));
        if ~isa(c_comp{i}, "Component")
            error(msg("GUILDA:PowerNetwork:NotComponent", "replace_local_controller", char(sv_comp(i)), class(c_comp{i})))
        end
    end
    l_rows = istable(opt.parameter) && height(opt.parameter) ~= 1;
    if l_rows && height(opt.parameter) ~= numel(sv_comp)
        error(msg("GUILDA:PowerNetwork:ParameterRowCount", "replace_local_controller", height(opt.parameter), numel(sv_comp)))
    end
    a_con = cell(numel(sv_comp), 1);
    for i = 1:numel(sv_comp)
        comp  = c_comp{i};
        a_top = comp.a_LocalController;
        if opt.Role == "pss"
            l_has = any(cellfun(@(c) c.s_role == "avr" && ~isempty(c.a_LocalController), a_top));
        else
            l_has = any(cellfun(@(c) c.s_role == opt.Role, a_top));
        end
        if l_has
            comp.remove_local_controller(Role=opt.Role);
        end
        para = opt.parameter;
        if l_rows
            para = para(i, :);
        end
        a_con{i} = comp.add_local_controller(opt.Key, parameter=para);
    end
end
