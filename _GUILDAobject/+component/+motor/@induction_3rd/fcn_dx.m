function dx = fcn_dx(t, x, V, u, param, omega0)
% Calculate the right side of the state equation.
%
% The state equation is `M*dx/dt = fcn_dx(...)`, with `M = diag([2H; 1; 1])` from
% `fcn_Mass`. The class description gives the equations; the factor $\omega_r^m$ of the load
% torque is $\max(\omega_r, 0)^m$, so it stays real when the rotor stops or turns backwards.
%
% See also fcn_Mass, Jacobi_dx
    arguments (Input)
        t      double        % [s] Time.
        x      double        % State vector in the order of `sv_x`.
        V      double        % [pu] Bus voltage as `[real; imag]`.
        u      double        % Input vector `[T0; Bc]`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Network frequency (`get_Hz`).
    end
    arguments (Output)
        dx  % Right side of the state equation in the order of `sv_x`.
    end
    Xm  = param(3);  Xr = param(5);
    dX  = Xm^2/(Xm + Xr);                      % X0 - X'
    wb  = 2*pi*omega0;
    k   = wb*param(4)/(Xm + Xr);               % 1/T0'
    s   = x(1);
    Er  = x(2);
    Ei  = x(3);
    Xp  = param(2) + Xm*Xr/(Xm + Xr);
    c_I = ([1,1j]*V - Er - 1j*Ei)/(param(1) + 1j*Xp);
    Ir  = real(c_I);
    Ii  = imag(c_I);
    wr  = 1 - s;
    Te  = Er*Ir + Ei*Ii;
    Tm  = u(1)*(param(7)*wr^2 + param(8)*wr + param(9))*max(wr, 0)^param(10);
    dx  = [Tm - Te;
           -k*(Er + dX*Ii) + wb*s*Ei;
           -k*(Ei - dX*Ir) - wb*s*Er];
end
