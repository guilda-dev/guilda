function [rv_Xequilibrium, rv_Uequilibrium] = get_equilibrium(obj, c_V, c_I, r_P, r_Q)
% Calculate the equilibrium state and the steady inputs from the power flow.
%
% Called by `set_equilibrium` with the power-flow solution. The PLL is locked on the bus
% voltage: `theta` is its angle (Vtq = 0) and the PLL integrator is 0. The current in the
% PLL frame, Ip + j Iq = c_I exp(-1j theta), is the current command (`Ipcmd`, `Iqcmd`) and,
% with no error, the integrator of each current PI controller. The source voltage in the
% PLL frame is Ed + j Eq = (c_V + (re + j xe) c_I) exp(-1j theta). The point is an
% equilibrium unless |c_I| > Imax (the current limit would be active).
%
% See also fcn_dx, Component.rv_Xequilibrium
arguments (Input)
    obj
    c_V                        % [pu] Complex bus voltage of the power-flow solution.
    c_I                        % [pu] Complex current injected into the bus.
    r_P = real(c_V*conj(c_I))  % [pu] Active power injected into the bus (not used).
    r_Q = imag(c_V*conj(c_I))  % [pu] Reactive power injected into the bus (not used).
end
arguments (Output)
    rv_Xequilibrium  % Equilibrium state in the order of `sv_x`.
    rv_Uequilibrium  % Steady input in the order of `sv_u`.
end
    p = obj.tab_parameter.dynamics;

    r_th = angle(c_V);
    c_Ip = c_I*exp(-1j*r_th);
    c_E  = (c_V + (p.re + 1j*p.xe)*c_I)*exp(-1j*r_th);

    rv_Xequilibrium = [r_th; 0; real(c_Ip); imag(c_Ip); real(c_E); imag(c_E)];
    rv_Uequilibrium = [real(c_Ip); imag(c_Ip)];
end
