function [Cyx, Dyv] = Jacobi_Y(t, x, V, param, omega0)
% Calculate the Jacobians of the output.
%
% Analytic derivatives of `fcn_Y`; the row of `dwPLL` is 0 while the PLL output is at a
% limit.
%
% See also fcn_Y
    arguments (Input)
        t      double        % [s] Time.
        x      double        % State vector in the order of `sv_x`.
        V      double        % [pu] Bus voltage as `[real; imag]`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Network frequency (`get_Hz`).
    end
    arguments (Output)
        Cyx  % Jacobian of `fcn_Y` with respect to `x`.
        Dyv  % Jacobian of `fcn_Y` with respect to `V` `[real; imag]`.
    end
    [Cix, Div] = component.GFLInverter.PLL.Jacobi_I(t, x, V, zeros(2,1), param, omega0);
    c_I  = component.GFLInverter.PLL.fcn_I(t, x, V, zeros(2,1), param, omega0);
    rv_I = [real(c_I), imag(c_I)];
    c = cos(x(1));
    s = sin(x(1));
    Vtd = V(1)*c + V(2)*s;
    Vtq = V(2)*c - V(1)*s;
    MRt = [c, s; -s, c];                         % rotation by -theta

    % P = Vre*Ire + Vim*Iim, Q = Vim*Ire - Vre*Iim
    rv_V  = [V(1), V(2)];
    rv_Vq = [V(2), -V(1)];
    % [Ip; Iq] = MRt*I: derivative of MRt with respect to theta is -J*MRt (J = [0 -1; 1 0])
    dIp_dx = MRt*Cix;
    dIp_dx(:,1) = dIp_dx(:,1) + [0, 1; -1, 0]*MRt*rv_I';
    dIp_dV = MRt*Div;
    l_free = param(9) < param(6)*Vtq + x(2) && param(6)*Vtq + x(2) < param(8);

    Cyx = [rv_V*Cix; rv_Vq*Cix; zeros(1,6); dIp_dx; l_free*[-param(6)*Vtd, 1, 0, 0, 0, 0]];
    Dyv = [rv_I + rv_V*Div; [-rv_I(2), rv_I(1)] + rv_Vq*Div; rv_V/norm(rv_V); dIp_dV; l_free*param(6)*[-s, c]];
end
