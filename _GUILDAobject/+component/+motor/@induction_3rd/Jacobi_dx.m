function [Axx,Bxv,Bxu] = Jacobi_dx(t, x, V, u, param, omega0)
% Calculate the Jacobians of the state equation.
%
% Analytic derivatives of `fcn_dx`. With $1/(R_s + jX') = G + jB$ the motor current is
% $I_r = G(V_r - E'_r) - B(V_i - E'_i)$, $I_i = B(V_r - E'_r) + G(V_i - E'_i)$, which gives the
% derivatives of $T_e = E'_rI_r + E'_iI_i$ and of the rotor equations. The load torque
% $T_0 q(\omega_r) f(\omega_r)$ with $q = A\omega_r^2 + B\omega_r + C$ and
% $f = \max(\omega_r, 0)^m$ has the derivative $-T_0(q'f + qf')$ in $s$, with
% $f' = m\,\omega_r^{m-1}$ for $\omega_r > 0$ and $f' = 0$ for $\omega_r \le 0$.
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
    r_q   = param(7)*wr^2 + param(8)*wr + param(9);   % quadratic factor of the load torque
    r_f   = max(wr, 0)^param(10);                     % exponential factor, max(wr,0)^m
    r_df  = 0;                                         % d(r_f)/d(wr): 0 for wr <= 0
    if wr > 0
        r_df = param(10)*wr^(param(10) - 1);
    end
    r_dTm = (2*param(7)*wr + param(8))*r_f + r_q*r_df; % d(Tm/T0)/d(wr); d(wr)/ds = -1

    Axx = [-u(1)*r_dTm,                       -(Ir - G*Er - B*Ei), -(Ii + B*Er - G*Ei);
           wb*Ei,                                 -k*(1 - dX*B),       k*dX*G + wb*s;
           -wb*Er,                                -k*dX*G - wb*s,      -k*(1 - dX*B)];
    Bxv = [-(G*Er + B*Ei), -(G*Ei - B*Er);
           -k*dX*B,        -k*dX*G;
            k*dX*G,        -k*dX*B];
    Bxu = [r_q*r_f, 0;
           0, 0;
           0, 0];
end
