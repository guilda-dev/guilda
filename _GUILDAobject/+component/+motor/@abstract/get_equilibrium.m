function [rv_Xequilibrium, rv_Uequilibrium] = get_equilibrium(obj, c_V, c_I, r_P, r_Q)
% Calculate the equilibrium state of the motor from the power flow.
%
% Called by `set_equilibrium` with the power-flow solution. The circuit takes the power
% $g|V|^2$ with $g = -P/|V|^2$ when its admittance $Y(s) = 1/Z(s)$ has $\mathrm{Re}\,Y(s) = g$.
% With $R = R_r/s$, $Z = (Z_aR + Z_b)/(R + jX_{rr})$, $Z_a = R_s + jX_0$,
% $Z_b = jR_sX_{rr} - X_sX_{rr} - X_mX_r$ and $X_{rr} = X_r + X_m$, multiplied by $s^2$ this is
% ```math
% q(s) = c_2 s^2 + c_1 s + c_0 = 0, \quad
% c_2 = R_sX_{rr}^2 - g|Z_b|^2, \quad c_1 = R_r\left(X_m^2 - 2g\,\mathrm{Re}(Z_a\bar{Z}_b)\right), \quad
% c_0 = R_r^2\left(R_s - g|Z_a|^2\right)
% ```
% and $\mathrm{Re}\,Y(s) - g = q(s)/|Z_aR_r + Z_bs|^2$. The root with $q'(s) = \sqrt{c_1^2 - 4c_2c_0}
% \ge 0$, where the consumed power rises with the slip (the stable side), is
% $s = 2c_0/(-c_1 - \sqrt{c_1^2 - 4c_2c_0})$. A negative discriminant or $|V| = 0$ stops with
% GUILDA:Component:MotorNoEquilibrium, and so does a load torque factor
% $\tau = (A\omega_r^2 + B\omega_r + C)\max(\omega_r, 0)^m = 0$ at the slip (no $T_0$ balances
% the torques). With the circuit current $I = V/Z(s)$ (from the bus into the motor), the
% inputs are $T_0 = T_e/\tau$ with the air-gap power
% $T_e = \mathrm{Re}(V\bar{I}) - R_s|I|^2$, and $B_c = (Q + \mathrm{Im}(V\bar{I}))/|V|^2$. The
% transient voltage of the third-order model is $E' = V - (R_s + jX')I$. The object is not
% changed.
%
% See also component.motor.abstract, fcn_dx
    arguments (Input)
        obj
        c_V                           % [pu] Complex bus voltage of the power-flow solution.
        c_I                           % [pu] Complex current injected into the bus.
        r_P = real( c_V*conj(c_I) );  % [pu] Active power injected into the bus.
        r_Q = imag( c_V*conj(c_I) );  % [pu] Reactive power injected into the bus.
    end
    arguments (Output)
        rv_Xequilibrium  % Equilibrium state in the order of `sv_x`.
        rv_Uequilibrium  % Steady inputs `[T0; Bc]`.
    end
    p   = obj.a_Parameter{cellfun(@(q) q.s_tag=="dynamics", obj.a_Parameter)}.tab_parameter;
    r_V = abs(c_V);
    if r_V == 0
        error(msg("GUILDA:Component:MotorNoEquilibrium", char(obj.s_tag), char(string(r_P)), "0", ...
                  "the bus voltage is 0"))
    end
    Xrr = p.Xr + p.Xm;
    Za  = p.Rs + 1j*(p.Xs + p.Xm);
    Zb  = 1j*p.Rs*Xrr - p.Xs*Xrr - p.Xm*p.Xr;
    g   = -r_P/r_V^2;
    c2  = p.Rs*Xrr^2 - g*abs(Zb)^2;
    c1  = p.Rr*(p.Xm^2 - 2*g*real(Za*conj(Zb)));
    c0  = p.Rr^2*(p.Rs - g*abs(Za)^2);
    r_D = c1^2 - 4*c2*c0;
    if r_D < 0
        if r_P > 0
            s_reason = "the power is beyond the largest power the machine can generate at this voltage";
        else
            s_reason = "the power is beyond the largest power of the motor at this voltage";
        end
        error(msg("GUILDA:Component:MotorNoEquilibrium", char(obj.s_tag), char(string(r_P)), char(string(r_V)), ...
                  s_reason))
    end
    r_den = -c1 - sqrt(r_D);
    if r_den ~= 0
        s = 2*c0/r_den;
    else
        s = (-c1 + sqrt(r_D))/(2*c2);
    end
    r_wr  = 1 - s;
    r_tau = (p.A*r_wr^2 + p.B*r_wr + p.C)*max(r_wr, 0)^p.m;
    if r_tau == 0
        error(msg("GUILDA:Component:MotorNoEquilibrium", char(obj.s_tag), char(string(r_P)), char(string(r_V)), ...
                  "the load torque factor (A*wr^2 + B*wr + C)*max(wr,0)^m is 0 at the slip " + s))
    end
    c_Z  = p.Rs + 1j*p.Xs + 1j*p.Xm*(p.Rr + 1j*s*p.Xr)/(p.Rr + 1j*s*Xrr);
    c_Im = c_V/c_Z;
    c_Sm = c_V*conj(c_Im);
    rv_Uequilibrium = [(real(c_Sm) - p.Rs*abs(c_Im)^2)/r_tau; (r_Q + imag(c_Sm))/r_V^2];

    if numel(obj.sv_x) == 1
        rv_Xequilibrium = s;
    else
        Xp  = p.Xs + p.Xm*p.Xr/Xrr;
        c_E = c_V - (p.Rs + 1j*Xp)*c_Im;
        rv_Xequilibrium = [s; real(c_E); imag(c_E)];
    end
end
