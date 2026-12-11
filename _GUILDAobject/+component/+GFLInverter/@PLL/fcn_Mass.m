function M = fcn_Mass(t, x, V, u, param, omega0)
% Return the mass matrix of the state equation.
%
% The state equation is `M*dx/dt = fcn_dx(...)`. The time constant `Te` of the firing delay
% sits on the rows of `Ed` and `Eq`; with `Te = 0` the source voltage is algebraic.
%
% See also fcn_dx
    arguments (Input)
        t      double        % [s] Time.
        x      double        % State vector in the order of `sv_x`.
        V      double        % [pu] Bus voltage as `[real; imag]`.
        u      double        % Input vector in the order of `sv_u`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Network frequency (`get_Hz`).
    end
    arguments (Output)
        M  % Mass matrix of the state equation.
    end
    M = diag([1, 1, 1, 1, param(3), param(3)]);
end
