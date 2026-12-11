function y = fcn_Y(t, x, V, param, omega0)
% Calculate the output passed to local controllers.
%
% Local controllers read the output by the names in `sv_y`: the power injected into the
% bus, the magnitude of the bus voltage, the current in the PLL frame and the frequency
% deviation of the PLL (limited to [wmin, wmax]). None of them depends on the input.
%
% See also Jacobi_Y
    arguments (Input)
        t      double        % [s] Time.
        x      double        % State vector in the order of `sv_x`.
        V      double        % [pu] Bus voltage as `[real; imag]`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Network frequency (`get_Hz`).
    end
    arguments (Output)
        y  % Output vector in the order of `sv_y`.
    end
    c_V   = V(1) + 1j*V(2);
    c_rot = exp(-1j*x(1));
    c_Ip  = (x(5) + 1j*x(6) - c_V*c_rot)/(param(1) + 1j*param(2));
    c_S   = c_V*conj(c_Ip/c_rot);
    y = [real(c_S); imag(c_S); abs(c_V); real(c_Ip); imag(c_Ip);
         min(max(param(6)*imag(c_V*c_rot) + x(2), param(9)), param(8))];
end
