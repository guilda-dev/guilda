function I = fcn_I(t, x, V, u, param, omega0)
% Calculate the current that the inverter injects into the bus.
%
% The current follows the convention of `c_Iequilibrium`: positive into the bus. It is the
% current of the source voltage (Ed + j Eq) exp(1j theta) behind re + j xe. The current
% limit acts on the current commands of the PI controllers (`fcn_dx`), not here.
%
% See also Jacobi_I, fcn_dx
    arguments (Input)
        t      double        % [s] Time.
        x      double        % State vector in the order of `sv_x`.
        V      double        % [pu] Bus voltage as `[real; imag]`.
        u      double        % Input vector in the order of `sv_u`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Network frequency (`get_Hz`; not used).
    end
    arguments (Output)
        I  % [pu] Complex current injected into the bus.
    end
    I = ((x(5) + 1j*x(6))*exp(1j*x(1)) - (V(1) + 1j*V(2)))/(param(1) + 1j*param(2));
end
