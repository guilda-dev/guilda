function PQ = getCompPQ(obj, x, V, u, param)
% Calculate the power that the inverter injects into the bus.
%
% Used by the continuation power flow (`f_PQ2Bus`): the power of the current of `fcn_I`,
% fault current limiting included.
%
% See also fcn_I
    arguments (Input)
        obj
        x     double  % State vector in the order of `sv_x`.
        V     double  % Bus voltage as `[abs; angle]` in [pu] and [rad].
        u     double  % Input vector in the order of `sv_u`.
        param double  % Dynamic parameters in the order of `sv_para`.
    end
    arguments (Output)
        PQ  % [pu] Active and reactive power `[P; Q]` injected into the bus.
    end
    c_V = V(1)*exp(1j*V(2));
    c_I = obj.fcn_I(0, x, [real(c_V); imag(c_V)], u, param, 0);
    c_S = c_V*conj(c_I);
    PQ  = [real(c_S); imag(c_S)];
end
