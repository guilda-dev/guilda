function [Axx, Bxv, Bxu] = Jacobi_dx(t, x, V, u, param, omega0)
% Calculate the Jacobians of the state equation.
%
% Analytic derivatives of `fcn_dx` while no limit and no clip of an integrator rate is
% active (the mode of the linearization at an equilibrium inside the limits). While one is
% active they are central differences of `fcn_dx` (`tools.fd_jacobian`, the step of the
% numerical Jacobians of Component), used only by the simulation.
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
    [~, l_limited] = component.GFLInverter.PLL.fcn_dx(t, x, V, u, param, omega0);
    if l_limited
        J = tools.fd_jacobian(@(z) component.GFLInverter.PLL.fcn_dx(t, z(1:6), z(7:8), z(9:10), param, omega0), ...
                              [x(:); V(:); u(:)], Step=0.5e-5);
        Axx = J(:, 1:6);
        Bxv = J(:, 7:8);
        Bxu = J(:, 9:10);
        return
    end

    Kip   = param(4);
    Kii   = param(5);
    Kppll = param(6);
    Kipll = param(7);
    c_Z   = param(1) + 1j*param(2);
    c_Y   = 1/c_Z;
    MZ    = [real(c_Z), -imag(c_Z); imag(c_Z), real(c_Z)];   % multiplication by Z
    MY    = [real(c_Y), -imag(c_Y); imag(c_Y), real(c_Y)];   % multiplication by 1/Z
    c = cos(x(1));
    s = sin(x(1));
    Vtd = V(1)*c + V(2)*s;
    Vtq = V(2)*c - V(1)*s;

    % derivatives of [Vtd; Vtq] and of the measured current [Ip; Iq] = MY*([Ed; Eq] - [Vtd; Vtq])
    dVp_dth = [Vtq; -Vtd];
    dVp_dV  = [c, s; -s, c];
    dIp_dx  = [-MY*dVp_dth, zeros(2,3), MY];
    dIp_dV  = -MY*dVp_dV;

    Axx = zeros(6, 6);
    Axx(1,:) = [-Kppll*Vtd, 1, 0, 0, 0, 0];
    Axx(2,:) = [-Kipll*Vtd, 0, 0, 0, 0, 0];
    Axx(3:4,:) = -Kii*dIp_dx;
    % E: Vp + Z*(Kip*(u - Ip) + xI) - E, with Z*MY = 1
    Axx(5:6,:) = [(1 + Kip)*dVp_dth, zeros(2,1), MZ, -(1 + Kip)*eye(2)];

    Bxv = [Kppll*dVp_dV(2,:); Kipll*dVp_dV(2,:); -Kii*dIp_dV; (1 + Kip)*dVp_dV];
    Bxu = [zeros(2,2); Kii*eye(2); Kip*MZ];
end
