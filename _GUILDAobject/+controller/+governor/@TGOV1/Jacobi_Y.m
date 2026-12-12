function [Cyx,Dyv,Dyu] = Jacobi_Y(t, x, V, u, param, omega0)
% Return the Jacobians of fcn_y.
    arguments (Input)
        t      double        % [s] Time.
        x      double        % States in the order of `sv_x`.
        V      double        % [pu] Terminal voltage of the parent [real; imag].
        u      double        % Inputs in the order of `sv_u`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Nominal frequency of the network.
    end
    arguments (Output)
        Cyx  % Jacobian of `fcn_y` with respect to `x`.
        Dyv  % Jacobian of `fcn_y` with respect to `V` `[real; imag]`.
        Dyu  % Jacobian of `fcn_y` with respect to `u`.
    end
    r_hp = param(4)/param(5);
    Cyx = param(1)*[r_hp, 1 - r_hp];
    Dyv = zeros(1,2);
    Dyu = param(1)*[-param(8), 0];
end
