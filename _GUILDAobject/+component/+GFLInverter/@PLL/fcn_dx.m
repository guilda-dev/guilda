function [dx, l_limited] = fcn_dx(t, x, V, u, param, omega0)
% Calculate the right side of the state equation.
%
% The state equation is `M*dx/dt = fcn_dx(...)`, with `M` from `fcn_Mass` (the time
% constant `Te` is in `M`). The class description gives the equations. The bus voltage and
% the current are turned into the dq frame of the PLL by exp(-1j theta). The PI outputs
% of the PLL and of the current loops are clipped to their limits (Q or P priority of the
% current, `dqflag`), and the rate k_i*e of each integrator is clipped to
% [K*(lo - v), K*(hi - v)] with K = 1000 1/s, where v is the PI output before the limit and
% [lo, hi] its limits: the PI output stops at a limit (approaching it with the time
% constant 1 ms) and leaves it as soon as k_i*e points inward.
%
% The second output is true when a limit or a clip is active (then `Jacobi_dx` uses
% finite differences).
%
% See also fcn_Mass, fcn_I, Jacobi_dx
    arguments (Input)
        t      double        % [s] Time.
        x      double        % State vector in the order of `sv_x`.
        V      double        % [pu] Bus voltage as `[real; imag]`.
        u      double        % Input vector in the order of `sv_u`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Network frequency (`get_Hz`; not used).
    end
    arguments (Output)
        dx         % Right side of the state equation in the order of `sv_x`.
        l_limited  % True when a limit of a PI output or a clip of an integrator rate is active.
    end
    Kip   = param(4);
    Kii   = param(5);
    Kipll = param(7);
    wmax  = param(8);
    wmin  = param(9);
    Imax  = param(10);
    Z     = param(1) + 1j*param(2);

    c_rot = exp(-1j*x(1));
    c_Vp  = (V(1) + 1j*V(2))*c_rot;            % Vtd + j Vtq
    c_E   = x(5) + 1j*x(6);
    c_Ip  = (c_E - c_Vp)/Z;                     % Ip + j Iq (measured, PLL frame)
    Vtq   = imag(c_Vp);

    % PLL
    vPLL = param(6)*Vtq + x(2);
    dw   = min(max(vPLL, wmin), wmax);
    [dxPLL, l_cPLL] = nonwindup(Kipll*Vtq, vPLL, wmin, wmax);

    % current PI controllers with the limit of the current (Q or P priority)
    ep = u(1) - real(c_Ip);
    eq = u(2) - imag(c_Ip);
    vp = Kip*ep + x(3);
    vq = Kip*eq + x(4);
    if param(11) == 0
        hq = Imax;
        iq = min(max(vq, -hq), hq);
        hp = sqrt(max(Imax^2 - iq^2, 0));
        ip = min(max(vp, -hp), hp);
    else
        hp = Imax;
        ip = min(max(vp, -hp), hp);
        hq = sqrt(max(Imax^2 - ip^2, 0));
        iq = min(max(vq, -hq), hq);
    end
    [dxIp, l_cp] = nonwindup(Kii*ep, vp, -hp, hp);
    [dxIq, l_cq] = nonwindup(Kii*eq, vq, -hq, hq);

    c_dE = c_Vp + Z*(ip + 1j*iq) - c_E;
    dx = [dw; dxPLL; dxIp; dxIq; real(c_dE); imag(c_dE)];
    l_limited = vPLL ~= dw || vp ~= ip || vq ~= iq || l_cPLL || l_cp || l_cq;
end

function [d, l_clip] = nonwindup(d, v, lo, hi)
% Clip the rate d of an integrator to [K*(lo - v), K*(hi - v)] (K = 1000 1/s; v: the PI output before the limit).
    arguments (Input)
        d   (1,1) double  % Rate k_i*e without the clip.
        v   (1,1) double  % PI output before the limit.
        lo  (1,1) double  % Lower limit of the PI output.
        hi  (1,1) double  % Upper limit of the PI output.
    end
    arguments (Output)
        d       (1,1) double   % Rate with the clip.
        l_clip  (1,1) logical  % True when the clip is active.
    end
    r_lo = 1e3*(lo - v);
    r_hi = 1e3*(hi - v);
    l_clip = d > r_hi || d < r_lo;
    d = max(min(d, r_hi), r_lo);
end
