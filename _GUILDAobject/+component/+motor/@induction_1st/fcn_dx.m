function dx = fcn_dx(t, x, V, u, param, omega0)
% Calculate the right side of the state equation.
%
% The state equation is `M*dx/dt = fcn_dx(...)`, with `M = 2H` from `fcn_Mass`:
% `dx = Tm - Te`. The class description gives the equations; the factor $\omega_r^m$ of the
% load torque is $\max(\omega_r, 0)^m$, so it stays real when the rotor stops or turns backwards.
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
    s   = x(1);
    c_V = [1,1j]*V;
    c_I = c_V/(param(1) + 1j*param(2) + 1j*param(3)*(param(4) + 1j*s*param(5))/(param(4) + 1j*s*(param(3) + param(5))));
    wr  = 1 - s;
    Te  = real(c_V*conj(c_I)) - param(1)*abs(c_I)^2;
    dx  = u(1)*(param(7)*wr^2 + param(8)*wr + param(9))*max(wr, 0)^param(10) - Te;
end
