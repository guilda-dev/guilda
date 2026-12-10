function dx = fcn_dx(t, x, V, u, param, omega0)
% Calculate the right side of the state equation.
%
% The state equation is `M*dx/dt = fcn_dx(...)`, with `M` from `fcn_Mass` (the filter time
% constant `T` is in `M`). The class description gives the equations. The power is that of
% the current of `fcn_I`, so it includes the fault current limiting. The integrators of
% the power limiting are non-windup: the rate k_i*e is clipped to
% [K*(lo - x_i), K*(hi - x_i)] with K = 1000 1/s, so an integrator stops at a limit of its
% interval [lo, hi] (approaching it with the time constant 1 ms) and leaves it as soon as
% k_i*e points inward. The rate is Lipschitz in x_i, also at the equilibrium, where the
% integrators sit at their limit 0.
%
% See also fcn_Mass, fcn_I, Jacobi_dx
    arguments (Input)
        t      double        % [s] Time.
        x      double        % State vector in the order of `sv_x`.
        V      double        % [pu] Bus voltage as `[real; imag]`.
        u      double        % Input vector in the order of `sv_u`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Network frequency (`get_Hz`).
    end
    arguments (Output)
        dx  % Right side of the state equation in the order of `sv_x`.
    end
    mp    = param(2);
    Pmax  = param(5);
    Pmin  = param(6);
    kpP   = param(7);
    kiP   = param(8);
    wLLim = param(9);
    wHLim = param(10);
    Qmax  = param(11);
    Qmin  = param(12);
    kiQ   = param(14);
    VLLim = param(15);
    VHLim = param(16);
    Pf    = x(2);
    Qf    = x(3);

    dw = min(max(kpP*(Pmax - Pf) + x(4), wLLim), 0) ...
       + min(max(kpP*(Pmin - Pf) + x(5), 0), wHLim);

    c_I = component.GFMInverter.Droop.fcn_I(t, x, V, u, param, omega0);
    c_S = (V(1) + 1j*V(2))*conj(c_I);

    dx = [2*pi*omega0*(mp*(u(1) - Pf) + dw);
          real(c_S) - Pf;
          imag(c_S) - Qf;
          nonwindup(kiP*(Pmax - Pf), x(4), wLLim, 0);
          nonwindup(kiP*(Pmin - Pf), x(5), 0, wHLim);
          nonwindup(kiQ*(Qmax - Qf), x(6), VLLim, 0);
          nonwindup(kiQ*(Qmin - Qf), x(7), 0, VHLim)];
end

function d = nonwindup(d, xi, lo, hi)
% Clip the rate d of the integrator xi to [K*(lo - xi), K*(hi - xi)] (K = 1000 1/s).
    arguments (Input)
        d   (1,1) double  % Rate k_i*e without the limit.
        xi  (1,1) double  % Integrator state.
        lo  (1,1) double  % Lower limit.
        hi  (1,1) double  % Upper limit.
    end
    arguments (Output)
        d   (1,1) double  % Rate with the limit.
    end
    d = max(min(d, 1e3*(hi - xi)), 1e3*(lo - xi));
end
