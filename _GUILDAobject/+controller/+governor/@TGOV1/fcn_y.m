function y = fcn_y(t, x, V, u, param, omega0)
% Return the output `Pmech = Prate*(T2/T3*Pv + (1-T2/T3)*Prh - Dt*omega)` [pu on the system base].
    arguments (Input)
        t      double        % [s] Time.
        x      double        % States in the order of `sv_x`.
        V      double        % [pu] Terminal voltage of the parent [real; imag].
        u      double        % Inputs in the order of `sv_u`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Nominal frequency of the network.
    end
    arguments (Output)
        y  % Outputs in the order of `sv_y`.
    end
    r_hp = param(4)/param(5);
    y = param(1)*(r_hp*x(1) + (1 - r_hp)*x(2) - param(8)*u(1));
end
