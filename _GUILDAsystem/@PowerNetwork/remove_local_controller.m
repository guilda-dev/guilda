function remove_local_controller(obj, sv_comp, opt)
% Remove the local controller of one role from each of several components.
%
% Calls Component.remove_local_controller(Role=...) on each component named in sv_comp,
% in that order. `Role` is the slot: "avr" (the AVR, together with the PSS under it),
% "pss" (the PSS under the AVR) or "governor", the same roles as gen.avr, gen.pss and
% gen.governor. The removed controllers are deleted, so a handle to them becomes invalid.
% To put another controller in the slot (e.g. "avr-static" in the place of an AVR), use
% PowerNetwork.replace_local_controller.
% Every tag is checked before anything changes: a tag that is not a component stops with
% GUILDA:PowerNetwork:NotComponent, and a component without a controller of the role with
% GUILDA:PowerNetwork:ControllerRoleNotFound. A call without Role stops with
% GUILDA:PowerNetwork:MissingOption.
%
% <@Examples>
% ```matlab
% net = network.IEEE9bus(LocalController=true);              % AVRs and PSSs
% net.remove_local_controller(["B001SG1","B002SG1"], Role="pss");
% net.remove_local_controller("B003SG1", Role="avr");         % the AVR and its PSS
% ```
%
% See also Component.remove_local_controller, PowerNetwork.add_local_controller, PowerNetwork.replace_local_controller
%
% <@Group> Model building
    arguments (Input)
        obj
        sv_comp  (1,:) string  % Tags of the components, e.g. ["B001SG1","B002SG1"].
        opt.Role (1,1) string {mustBeMember(opt.Role, ["avr","pss","governor"])}  % Slot of the controller to remove (required), e.g. Role="pss"; "avr" also removes the PSS under it.
    end
    if ~isfield(opt, "Role")
        error(msg("GUILDA:PowerNetwork:MissingOption", "remove_local_controller", "Role"))
    end
    c_comp = cell(numel(sv_comp), 1);
    for i = 1:numel(sv_comp)
        c_comp{i} = obj.get_element(sv_comp(i));
        if ~isa(c_comp{i}, "Component")
            error(msg("GUILDA:PowerNetwork:NotComponent", "remove_local_controller", char(sv_comp(i)), class(c_comp{i})))
        end
        a_top = c_comp{i}.a_LocalController;
        if opt.Role == "pss"
            l_has = any(cellfun(@(c) c.s_role == "avr" && ~isempty(c.a_LocalController), a_top));
        else
            l_has = any(cellfun(@(c) c.s_role == opt.Role, a_top));
        end
        if ~l_has
            error(msg("GUILDA:PowerNetwork:ControllerRoleNotFound", char(opt.Role), char(sv_comp(i))))
        end
    end
    for i = 1:numel(sv_comp)
        c_comp{i}.remove_local_controller(Role=opt.Role);
    end
end
