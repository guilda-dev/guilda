function M = fcn_Mass(t, x, V, u, param, omega0)
% Return the mass matrix of the state equation.
%
% The state equation is `M*dx/dt = fcn_dx(...)` with `M = diag([2H; 1; 1])`.
%
% See also fcn_dx
    arguments (Input)
        t      double        % [s] Time.
        x      double        % State vector in the order of `sv_x`.
        V      double        % [pu] Bus voltage as `[real; imag]`.
        u      double        % Input vector `[T0; Bc]`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Network frequency (`get_Hz`).
    end
    arguments (Output)
        M  % Mass matrix of the state equation.
    end
    M = diag([2*param(6); 1; 1]);
end
