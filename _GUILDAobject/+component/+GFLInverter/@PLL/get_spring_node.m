function [cv_E, rv_P, rv_Iq, cv_I] = get_spring_node(rm_x, rm_V, rm_I, rm_u, rr_param)
% Return the internal voltage node and the sizes of its arrows for the spring-mass drawings.
%
% The own node of the inverter is its source voltage E = V + (re + j xe) I =
% (Ed + j Eq) exp(1j theta), joined to the bus by re + j xe in the spring-mass drawings
% (`GraphSpring2D`, `GraphSpring3D`). The arrows are sized at the node:
% P = real(E.*conj(I)), Iq = imag(E.*conj(I))./abs(E).
%
% All arguments are vectorized over time: column k is time k (n_t columns). `rm_I` and
% `rm_u` are not used: the current is computed from the states and the voltage.
%
% See also Component.get_spring_node, fcn_I
    arguments (Input)
        rm_x     double  % States (n_x × n_t) in the order of `sv_x`.
        rm_V     double  % [pu] Bus voltage (2 × n_t) as `[real; imag]`.
        rm_I     double  % [pu] Current attributed to this component (2 × n_t); not used.
        rm_u     double  % Inputs (n_u × n_t) in the order of `sv_u`; not used.
        rr_param double  % Dynamic parameters in the order of `sv_para`.
    end
    arguments (Output)
        cv_E   % [pu] Complex internal voltage phasor (1 × n_t).
        rv_P   % [pu] Active power at the internal node (1 × n_t).
        rv_Iq  % [pu] Reactive-current magnitude Q/|E| (1 × n_t).
        cv_I   % [pu] Complex current injected into the bus (1 × n_t), equal to `fcn_I`.
    end
    cv_E  = ([1, 1j]*rm_x(5:6,:)) .* exp(1j*rm_x(1,:));
    cv_I  = (cv_E - [1, 1j]*rm_V)/(rr_param(1) + 1j*rr_param(2));
    cv_S  = cv_E .* conj(cv_I);
    rv_P  = real(cv_S);
    rv_Iq = imag(cv_S) ./ abs(cv_E);
end
