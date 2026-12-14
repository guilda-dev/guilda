function [Cix,Div,Diu] = Jacobi_I(t, x, V, u, param, omega0)
% Calculate the Jacobians of the bus current.
%
% Analytic derivatives of `fcn_I`, with the current split as `[real; imag]`. The current
% is $K V$ with $K = -1/Z(s) - jB_c$, so its derivative with respect to the slip is
% $V\,(dZ/ds)/Z^2$, that with respect to `[Vre; Vim]` is `[real(K), -imag(K); imag(K), real(K)]`,
% and that with respect to `Bc` is $-jV$.
%
% See also fcn_I
    arguments (Input)
        t      double        % [s] Time.
        x      double        % State vector in the order of `sv_x`.
        V      double        % [pu] Bus voltage as `[real; imag]`.
        u      double        % Input vector `[T0; Bc]`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Network frequency (`get_Hz`).
    end
    arguments (Output)
        Cix  % Jacobian of the bus current `[real; imag]` with respect to `x`.
        Div  % Jacobian of the bus current `[real; imag]` with respect to `V` `[real; imag]`.
        Diu  % Jacobian of the bus current `[real; imag]` with respect to `u`.
    end
    s   = x(1);
    Rs  = param(1);  Xs = param(2);  Xm = param(3);  Rr = param(4);  Xr = param(5);
    c_den = Rr + 1j*s*(Xm + Xr);
    c_Z   = Rs + 1j*Xs + 1j*Xm*(Rr + 1j*s*Xr)/c_den;
    c_dZ  = Rr*Xm^2/c_den^2;
    c_dI  = ([1,1j]*V)*c_dZ/c_Z^2;
    c_K   = -1/c_Z - 1j*u(2);

    Cix = [real(c_dI); imag(c_dI)];
    Div = [real(c_K), -imag(c_K); imag(c_K), real(c_K)];
    Diu = [0,  V(2);
           0, -V(1)];
end
