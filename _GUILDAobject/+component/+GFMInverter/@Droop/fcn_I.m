function [I, l_limited] = fcn_I(t, x, V, u, param, omega0)
% Calculate the current that the inverter injects into the bus.
%
% The current follows the convention of `c_Iequilibrium`: positive into the bus. It is the
% current of the droop voltage E_droop*exp(1j*delta) behind `XL`; when its magnitude
% exceeds `Imax`, the virtual resistor Re of the class description is put in series with
% `XL`, which keeps the magnitude at `Imax` (Du et al. 2024, Fig. 9).
%
% Re of the paper is sqrt(g) with g = |dE|^2/Imax^2 - XL^2 > 0 (dE: the droop voltage minus
% the bus voltage). Its derivative is infinite at the switch g = 0, and there the limited
% and the unlimited dynamics can drive |I0| toward each other (a sliding mode on
% |I0| = Imax); the implicit solvers stop at it. So Re is rounded to the C1 function
% g^1.5/(g + beta) with beta = 1e-5: Re and its derivative are 0 at the switch, as in
% the unlimited mode. The magnitude of the current exceeds Imax by at most 4.3e-4
% (relative, with XL = 0.15) just after the switch, and by less away from it (|I| =
% 2.00008 instead of 2 for a bolted fault with XL = 0.15, Imax = 2).
%
% See also Jacobi_I, fcn_dx
    arguments (Input)
        t      double        % [s] Time.
        x      double        % State vector in the order of `sv_x`.
        V      double        % [pu] Bus voltage as `[real; imag]`.
        u      double        % Input vector in the order of `sv_u`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Network frequency (`get_Hz`; not used).
    end
    arguments (Output)
        I          % [pu] Complex current injected into the bus.
        l_limited  % True when the fault current limiting is active.
    end
    XL   = param(1);
    mq   = param(3);
    Imax = param(17);
    Qf   = x(3);

    dV = min(max(param(13)*(param(11) - Qf) + x(6), param(15)), 0) ...
       + min(max(param(13)*(param(12) - Qf) + x(7), 0), param(16));
    E  = u(2) - mq*Qf + dV;

    c_dE = E*exp(1j*x(1)) - (V(1) + 1j*V(2));
    I    = c_dE/(1j*XL);
    l_limited = abs(I) > Imax;
    if l_limited
        g  = abs(c_dE)^2/Imax^2 - XL^2;
        Re = g^1.5/(g + 1e-5);   % sqrt(g) rounded (C1) at the switch
        I  = c_dE/(Re + 1j*XL);
    end
end
