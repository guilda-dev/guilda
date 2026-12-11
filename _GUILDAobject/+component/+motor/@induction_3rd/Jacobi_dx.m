function [Axx,Bxv,Bxu] = Jacobi_dx(t, x, V, u, param, omega0)
% Calculate the Jacobians of the state equation.
%
% Analytic derivatives of `fcn_dx`. With $1/(R_s + jX') = G + jB$ the motor current is
% $I_r = G(V_r - E'_r) - B(V_i - E'_i)$, $I_i = B(V_r - E'_r) + G(V_i - E'_i)$, which gives the
% derivatives of $T_e = E'_rI_r + E'_iI_i$ and of the rotor equations.
%
% See also fcn_dx
    arguments (Input)
        t      double        % [s] Time.
        x      double        % State vector in the order of `sv_x`.
        V      double        % [pu] Bus voltage as `[real; imag]`.
        u      double        % Input vector `[T0; Bc]`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Network frequency (`get_Hz`).
    end
    arguments (Output)
        Axx  % Jacobian of `fcn_dx` with respect to `x`.
        Bxv  % Jacobian of `fcn_dx` with respect to `V` `[real; imag]`.
        Bxu  % Jacobian of `fcn_dx` with respect to `u`.
    end
    Rs  = param(1);  Xm = param(3);  Xr = param(5);
    Xp  = param(2) + Xm*Xr/(Xm + Xr);
    dX  = Xm^2/(Xm + Xr);
    wb  = 2*pi*omega0;
    k   = wb*param(4)/(Xm + Xr);
    s   = x(1);
    Er  = x(2);
    Ei  = x(3);
    c_Y = 1/(Rs + 1j*Xp);
    G   = real(c_Y);
    B   = imag(c_Y);
    c_I = c_Y*([1,1j]*V - Er - 1j*Ei);
    Ir  = real(c_I);
    Ii  = imag(c_I);
    wr  = 1 - s;

    Axx = [-u(1)*(param(8) + 2*param(9)*wr), -(Ir - G*Er - B*Ei), -(Ii + B*Er - G*Ei);
           wb*Ei,                                 -k*(1 - dX*B),       k*dX*G + wb*s;
           -wb*Er,                                -k*dX*G - wb*s,      -k*(1 - dX*B)];
    Bxv = [-(G*Er + B*Ei), -(G*Ei - B*Er);
           -k*dX*B,        -k*dX*G;
            k*dX*G,        -k*dX*B];
    Bxu = [param(7) + param(8)*wr + param(9)*wr^2, 0;
           0, 0;
           0, 0];
end
