function [rv_Xequilibrium, rv_Uequilibrium] = get_equilibrium(obj, c_V, c_I, r_P, r_Q)
% Calculate the equilibrium state and the steady inputs from the power flow.
%
% Called by `set_equilibrium` with the power-flow solution. The droop voltage is the
% voltage behind the coupling reactance, E = c_V + 1j*XL*c_I: its angle is `delta`. The
% filtered powers equal the bus power and the frequency deviation is 0. Inside the limits
% (Pmin <= r_P <= Pmax, Qmin <= r_Q <= Qmax) the integrators of the power limiting are 0,
% `Pset` = r_P and `Vset` = |E| + mq*r_Q (the reactive power set point is 0). Outside a
% limit, the integrator of that limit stands at its saturation (e.g. xQmax = VLLim when
% r_Q > Qmax), where it stays, and the set point absorbs its output:
% `Pset` = r_P - (xPmax + xPmin)/mp and `Vset` = |E| + mq*r_Q - (xQmax + xQmin). The point
% is an equilibrium unless |c_I| > Imax (the fault current limiting would be active).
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
    p = obj.tab_parameter.dynamics;

    c_E = c_V + 1j*p.XL*c_I;

    % saturated integrators outside the limits (their path then outputs exactly that value)
    xPmax = p.wLLim*(r_P > p.Pmax);
    xPmin = p.wHLim*(r_P < p.Pmin);
    xQmax = p.VLLim*(r_Q > p.Qmax);
    xQmin = p.VHLim*(r_Q < p.Qmin);
    r_dw  = xPmax + xPmin;
    if r_dw ~= 0
        r_dw = r_dw/p.mp;
    end

    rv_Xequilibrium = [angle(c_E); r_P; r_Q; xPmax; xPmin; xQmax; xQmin];
    rv_Uequilibrium = [r_P - r_dw; abs(c_E) + p.mq*r_Q - (xQmax + xQmin)];
end
