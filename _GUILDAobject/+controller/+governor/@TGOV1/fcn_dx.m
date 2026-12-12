function dx = fcn_dx(t, x, V, u, param, omega0)
% Return the right-hand side `f` of `M*dx/dt = f` (M: fcn_Mass), with the non-windup valve limits.
    arguments (Input)
        t      double        % [s] Time.
        x      double        % [pu] State `[Pv; Prh]`.
        V      double        % [pu] Terminal voltage of the parent [real; imag].
        u      double        % [pu] Input `[omega; Pref]`.
        param  double        % Parameter vector in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Nominal frequency of the network.
    end
    arguments (Output)
        dx  % Right side of the state equation in the order of `sv_x`.
    end
    r_valve = controller.governor.abstract.servo_rate((u(2) - u(1))/param(2) - x(1), x(1), 1, ...
                                                      -Inf, Inf, param(7), param(6));
    dx = [r_valve;
          x(1) - x(2)];
end
