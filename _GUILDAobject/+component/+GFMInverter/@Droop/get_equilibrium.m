function [rv_Xequilibrium, rv_Uequilibrium] = get_equilibrium(obj, c_V, c_I, r_P, r_Q)
% Calculate the equilibrium state and the steady inputs from the power flow.
%
% Called by `set_equilibrium` with the power-flow solution. The droop voltage is the
% voltage behind the coupling reactance, E = c_V + 1j*XL*c_I: its angle is `delta`. The
% filtered powers equal the bus power, `Pset` = r_P (the frequency deviation is 0) and
% `Vset` = |E| + mq*r_Q (the reactive power set point is 0). The integrators of the power
% limiting are 0. This is an equilibrium only when Pmin < r_P < Pmax, Qmin < r_Q < Qmax
% and |c_I| < Imax (otherwise a limiting path is active and dx is not 0).
%
% See also fcn_dx, Component.rv_Xequilibrium
arguments (Input)
    obj
    c_V                        % [pu] Complex bus voltage of the power-flow solution.
    c_I                        % [pu] Complex current injected into the bus.
    r_P = real(c_V*conj(c_I))  % [pu] Active power injected into the bus.
    r_Q = imag(c_V*conj(c_I))  % [pu] Reactive power injected into the bus.
end
arguments (Output)
    rv_Xequilibrium  % Equilibrium state in the order of `sv_x`.
    rv_Uequilibrium  % Steady input in the order of `sv_u`.
end
    XL = obj.tab_parameter.dynamics{:,'XL'};
    mq = obj.tab_parameter.dynamics{:,'mq'};

    c_E = c_V + 1j*XL*c_I;

    rv_Xequilibrium = [angle(c_E); r_P; r_Q; 0; 0; 0; 0];
    rv_Uequilibrium = [r_P; abs(c_E) + mq*r_Q];
end
