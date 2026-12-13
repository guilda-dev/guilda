function [Axx,Bxv,Bxu] = Jacobi_dx(t, x, V, u, param, omega0)
% Calculate the Jacobians of the state equation.
%
% Analytic derivatives of `fcn_dx`. With $T_e = |V|^2 N/D$, $N = \mathrm{Re}\,Z_p(s)$,
% $D = |Z(s)|^2$ and $dZ/ds = R_rX_m^2/(R_r + js(X_m + X_r))^2$,
% $\partial T_e/\partial s = |V|^2 (N'D - ND')/D^2$ with $N' = \mathrm{Re}(dZ/ds)$ and
% $D' = 2\,\mathrm{Re}(\bar{Z}\,dZ/ds)$. The load torque $T_0 q(\omega_r) f(\omega_r)$ with
% $q = A\omega_r^2 + B\omega_r + C$ and $f = \max(\omega_r, 0)^m$ has the derivative
% $-T_0(q'f + qf')$ in $s$, with $f' = m\,\omega_r^{m-1}$ for $\omega_r > 0$ and $f' = 0$ for
% $\omega_r \le 0$.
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
    s   = x(1);
    Rs  = param(1);  Xs = param(2);  Xm = param(3);  Rr = param(4);  Xr = param(5);
    c_den = Rr + 1j*s*(Xm + Xr);
    c_Zp  = 1j*Xm*(Rr + 1j*s*Xr)/c_den;
    c_Z   = Rs + 1j*Xs + c_Zp;
    c_dZ  = Rr*Xm^2/c_den^2;
    N  = real(c_Zp);
    D  = abs(c_Z)^2;
    dN = real(c_dZ);
    dD = 2*real(conj(c_Z)*c_dZ);
    w  = V(1)^2 + V(2)^2;
    wr = 1 - s;
    r_q   = param(7)*wr^2 + param(8)*wr + param(9);   % quadratic factor of the load torque
    r_f   = max(wr, 0)^param(10);                     % exponential factor, max(wr,0)^m
    r_df  = 0;                                         % d(r_f)/d(wr): 0 for wr <= 0
    if wr > 0
        r_df = param(10)*wr^(param(10) - 1);
    end
    r_dTm = (2*param(7)*wr + param(8))*r_f + r_q*r_df; % d(Tm/T0)/d(wr); d(wr)/ds = -1

    Axx = -u(1)*r_dTm - w*(dN*D - N*dD)/D^2;
    Bxv = -2*[V(1), V(2)]*N/D;
    Bxu = [r_q*r_f, 0];
end
