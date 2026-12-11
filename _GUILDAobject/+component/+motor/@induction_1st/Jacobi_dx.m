function [Axx,Bxv,Bxu] = Jacobi_dx(t, x, V, u, param, omega0)
% Calculate the Jacobians of the state equation.
%
% Analytic derivatives of `fcn_dx`. With $T_e = |V|^2 N/D$, $N = \mathrm{Re}\,Z_p(s)$,
% $D = |Z(s)|^2$ and $dZ/ds = R_rX_m^2/(R_r + js(X_m + X_r))^2$,
% $\partial T_e/\partial s = |V|^2 (N'D - ND')/D^2$ with $N' = \mathrm{Re}(dZ/ds)$ and
% $D' = 2\,\mathrm{Re}(\bar{Z}\,dZ/ds)$.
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

    Axx = -u(1)*(param(8) + 2*param(9)*wr) - w*(dN*D - N*dD)/D^2;
    Bxv = -2*[V(1), V(2)]*N/D;
    Bxu = [param(7) + param(8)*wr + param(9)*wr^2, 0];
end
