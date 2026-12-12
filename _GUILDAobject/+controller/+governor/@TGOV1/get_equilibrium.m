function [rv_Xequilibrium, rv_Uequilibrium] = get_equilibrium(obj, V, u, x) %#ok<INUSD>
% Return the equilibrium state and the input Pref; nothing is stored.
% The valve position is the turbine output `Pmech/Prate` of the generator's equilibrium
% (at `omega = 0`), the lead-lag is at rest (`Prh = Pv`) and `Pref = R*Pv`. An error is
% raised when the valve position is outside `[VMIN, VMAX]`.
    arguments (Input)
        obj
        V  % [pu] Complex terminal voltage of the generator at the equilibrium (unused).
        u  % [pu] Equilibrium input of the generator `[Pmech; Vfield]`.
        x = zeros(0,1)  % State of the component at the point (unused).
    end
    arguments (Output)
        rv_Xequilibrium  % Equilibrium state in the order of `sv_x`.
        rv_Uequilibrium  % Equilibrium input in the order of `sv_u`.
    end
    tab = obj.tab_parameter.dynamics;
    [r_P0, r_Prate] = obj.initial_output(u);
    if ~(r_P0 >= tab{:,'VMIN'} && r_P0 <= tab{:,'VMAX'})
        error(msg("GUILDA:TGOV1:OutputOutOfRange", char(obj.s_tag), num2str(r_P0), num2str(r_Prate), ...
                  num2str(tab{:,'VMIN'}), num2str(tab{:,'VMAX'})))
    end
    rv_Xequilibrium = [r_P0; r_P0];
    rv_Uequilibrium = [0; tab{:,'R'}*r_P0];
end
