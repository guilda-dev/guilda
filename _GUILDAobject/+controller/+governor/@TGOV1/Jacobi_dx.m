function [Axx,Bxv,Bxu] = Jacobi_dx(t, x, V, u, param, omega0)
% Return the Jacobians of fcn_dx on the active branch of the valve limits.
    arguments (Input)
        t      double        % [s] Time.
        x      double        % States in the order of `sv_x`.
        V      double        % [pu] Terminal voltage of the parent [real; imag].
        u      double        % Inputs in the order of `sv_u`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Nominal frequency of the network.
    end
    arguments (Output)
        Axx  % Jacobian of `fcn_dx` with respect to `x`.
        Bxv  % Jacobian of `fcn_dx` with respect to `V` `[real; imag]`.
        Bxu  % Jacobian of `fcn_dx` with respect to `u`.
    end
    [~, r_slope] = controller.governor.abstract.servo_rate((u(2) - u(1))/param(2) - x(1), x(1), 1, ...
                                                           -Inf, Inf, param(7), param(6));
    Axx = [-r_slope, 0;
            1,      -1];
    Bxv = zeros(2,2);
    Bxu = [-r_slope/param(2), r_slope/param(2);
            0,                0];
end
