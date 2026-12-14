function I = fcn_I(t, x, V, u, param, omega0)
% Calculate the current that the component injects into the bus.
%
% The current follows the convention of `c_Iequilibrium`: positive into the bus. It is
% `-(V - E')/(Rs + jX') - j*Bc*V`, the motor current reversed plus that of the shunt.
%
% See also Jacobi_I
    arguments (Input)
        t      double        % [s] Time.
        x      double        % State vector in the order of `sv_x`.
        V      double        % [pu] Bus voltage as `[real; imag]`.
        u      double        % Input vector `[T0; Bc]`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Network frequency (`get_Hz`).
    end
    arguments (Output)
        I  % [pu] Complex current injected into the bus.
    end
    c_V = [1,1j]*V;
    Xp  = param(2) + param(3)*param(5)/(param(3) + param(5));
    I   = -(c_V - x(2) - 1j*x(3))/(param(1) + 1j*Xp) - 1j*u(2)*c_V;
end
