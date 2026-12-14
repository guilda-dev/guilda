function [Cix,Div,Diu] = Jacobi_I(t, x, V, u, param, omega0)
% Calculate the Jacobians of the bus current.
%
% Analytic derivatives of `fcn_I`, with the current split as `[real; imag]`. With
% $Y = 1/(R_s + jX')$ the current is $-Y(V - E') - jB_cV$: its derivative with respect to
% $E'_r$ is $Y$, to $E'_i$ is $jY$, to `[Vre; Vim]` that of the multiplication by
% $K = -Y - jB_c$, and to `Bc` is $-jV$.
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
    Xp  = param(2) + param(3)*param(5)/(param(3) + param(5));
    c_Y = 1/(param(1) + 1j*Xp);
    c_K = -c_Y - 1j*u(2);

    Cix = [0, real(c_Y), -imag(c_Y);
           0, imag(c_Y),  real(c_Y)];
    Div = [real(c_K), -imag(c_K); imag(c_K), real(c_K)];
    Diu = [0,  V(2);
           0, -V(1)];
end
