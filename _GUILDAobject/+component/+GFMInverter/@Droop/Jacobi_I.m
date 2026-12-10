function [Cix, Div, Diu] = Jacobi_I(t, x, V, u, param, omega0)
% Calculate the Jacobians of the bus current.
%
% Analytic derivatives of `fcn_I`, with the current split as `[real; imag]`, while the
% current is below `Imax` (the mode of the linearization). While the fault current
% limiting is active they are central differences of `fcn_I` (`tools.fd_jacobian`, the
% step of the numerical Jacobians of Component), used only by the simulation.
%
% See also fcn_I, Jacobi_dx
    arguments (Input)
        t      double        % [s] Time.
        x      double        % State vector in the order of `sv_x`.
        V      double        % [pu] Bus voltage as `[real; imag]`.
        u      double        % Input vector in the order of `sv_u`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Network frequency (`get_Hz`).
    end
    arguments (Output)
        Cix  % Jacobian of the bus current `[real; imag]` with respect to `x`.
        Div  % Jacobian of the bus current `[real; imag]` with respect to `V` `[real; imag]`.
        Diu  % Jacobian of the bus current `[real; imag]` with respect to `u`.
    end
    [~, l_limited] = component.GFMInverter.Droop.fcn_I(t, x, V, u, param, omega0);
    if l_limited
        % the difference quotient of the complex current: real and imaginary parts are its rows
        J = tools.fd_jacobian(@(z) component.GFMInverter.Droop.fcn_I(t, z(1:7), z(8:9), z(10:11), param, omega0), ...
                              [x(:); V(:); u(:)], Step=0.5e-5);
        J = [real(J); imag(J)];
        Cix = J(:, 1:7);
        Div = J(:, 8:9);
        Diu = J(:, 10:11);
        return
    end

    XL = param(1);
    mq = param(3);
    kpQ = param(13);
    Qf = x(3);
    delta = x(1);

    vQmax = kpQ*(param(11) - Qf) + x(6);
    vQmin = kpQ*(param(12) - Qf) + x(7);
    l_max = vQmax > param(15) && vQmax < 0;   % upper path not clipped
    l_min = vQmin > 0 && vQmin < param(16);   % lower path not clipped
    E = u(2) - mq*Qf + min(max(vQmax, param(15)), 0) + min(max(vQmin, 0), param(16));

    % I = (E*exp(1j*delta) - V)/(1j*XL): Ire = (E sin(delta) - Vim)/XL, Iim = (Vre - E cos(delta))/XL
    dI_dd = [E*cos(delta); E*sin(delta)]/XL;
    dI_dE = [sin(delta); -cos(delta)]/XL;
    dE_dQf = -mq - kpQ*(l_max + l_min);

    Cix = [dI_dd, zeros(2,1), dI_dE*dE_dQf, zeros(2,2), dI_dE*l_max, dI_dE*l_min];
    Div = [0, -1; 1, 0]/XL;
    Diu = [zeros(2,1), dI_dE];

end
