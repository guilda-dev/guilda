function [Axx, Bxv, Bxu] = Jacobi_dx(t, x, V, u, param, omega0)
% Calculate the Jacobians of the state equation.
%
% Analytic derivatives of `fcn_dx` at the given point, used for linearization. The power
% P + jQ = V conj(I) is differentiated through the Jacobians of the current (`Jacobi_I`),
% which are analytic while the current is below `Imax`. A clipped power limiting path has
% no derivative. The row of a non-windup integrator is that of its rate k_i*e, or -K on
% its own state while the rate is clipped by K*(limit - x_i) (as in `fcn_dx`).
%
% See also fcn_dx, Jacobi_I
    arguments (Input)
        t      double        % [s] Time.
        x      double        % State vector in the order of `sv_x`.
        V      double        % [pu] Bus voltage as `[real; imag]`.
        u      double        % Input vector in the order of `sv_u`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Network frequency (`get_Hz`).
    end
    arguments (Output)
        Axx  % Jacobian of `fcn_dx` with respect to `x`.
        Bxv  % Jacobian of `fcn_dx` with respect to `V` `[real; imag]`.
        Bxu  % Jacobian of `fcn_dx` with respect to `u`.
    end
    ws   = 2*pi*omega0;
    mp   = param(2);
    kpP  = param(7);
    kiP  = param(8);
    kiQ  = param(14);
    Pf   = x(2);
    Qf   = x(3);

    vPmax = kpP*(param(5) - Pf) + x(4);
    vPmin = kpP*(param(6) - Pf) + x(5);
    l_max = vPmax > param(9) && vPmax < 0;    % upper path not clipped
    l_min = vPmin > 0 && vPmin < param(10);   % lower path not clipped

    c_I  = component.GFMInverter.Droop.fcn_I(t, x, V, u, param, omega0);
    rv_I = [real(c_I), imag(c_I)];
    [Cix, Div, Diu] = component.GFMInverter.Droop.Jacobi_I(t, x, V, u, param, omega0);

    % P = Vre*Ire + Vim*Iim, Q = Vim*Ire - Vre*Iim
    rv_V  = [V(1), V(2)];
    rv_Vq = [V(2), -V(1)];
    dP_dx = rv_V*Cix;
    dQ_dx = rv_Vq*Cix;
    dP_dV = rv_I + rv_V*Div;
    dQ_dV = [-rv_I(2), rv_I(1)] + rv_Vq*Div;
    dP_du = rv_V*Diu;
    dQ_du = rv_Vq*Diu;

    Axx = zeros(7, 7);
    Axx(1,:) = ws*[0, -mp - kpP*(l_max + l_min), 0, l_max, l_min, 0, 0];
    Axx(2,:) = dP_dx - [0, 1, 0, 0, 0, 0, 0];
    Axx(3,:) = dQ_dx - [0, 0, 1, 0, 0, 0, 0];
    Axx(4,[2,4]) = rate_row(kiP*(param(5) - Pf),  x(4), param(9), 0,  -kiP);
    Axx(5,[2,5]) = rate_row(kiP*(param(6) - Pf),  x(5), 0, param(10), -kiP);
    Axx(6,[3,6]) = rate_row(kiQ*(param(11) - Qf), x(6), param(15), 0, -kiQ);
    Axx(7,[3,7]) = rate_row(kiQ*(param(12) - Qf), x(7), 0, param(16), -kiQ);

    Bxv = [zeros(1,2); dP_dV; dQ_dV; zeros(4,2)];
    Bxu = [ws*mp, 0; dP_du; dQ_du; zeros(4,2)];
end

function rv = rate_row(d, xi, lo, hi, r_de)
% Derivatives [with respect to the filtered power, with respect to xi] of the clipped rate of fcn_dx.
    arguments (Input)
        d    (1,1) double  % Rate k_i*e without the limit.
        xi   (1,1) double  % Integrator state.
        lo   (1,1) double  % Lower limit.
        hi   (1,1) double  % Upper limit.
        r_de (1,1) double  % Derivative of d with respect to the filtered power (-k_i).
    end
    arguments (Output)
        rv   (1,2) double  % [d/dPf or d/dQf, d/dxi].
    end
    if d > 1e3*(hi - xi) || d < 1e3*(lo - xi)
        rv = [0, -1e3];   % clipped: K*(limit - xi)
    else
        rv = [r_de, 0];
    end
end
