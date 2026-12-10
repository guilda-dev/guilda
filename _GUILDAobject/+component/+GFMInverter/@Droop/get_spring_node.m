function [cv_E, rv_P, rv_Iq, cv_I] = get_spring_node(rm_x, rm_V, rm_I, rm_u, rr_param)
% Return the internal voltage node and the sizes of its arrows for the spring-mass drawings.
%
% The own node of the inverter is the voltage behind the coupling reactance `XL`,
% E = V + 1j*XL*I, joined to the bus by `XL` in the spring-mass drawings (`GraphSpring2D`,
% `GraphSpring3D`). It is the droop voltage E_droop*exp(1j*delta) while the current is
% below `Imax`, and the limited internal voltage of Du et al. (2024), eq. (13-b), while the
% fault current limiting is active. The arrows are sized at the node:
% P = real(E.*conj(I)), Iq = imag(E.*conj(I))./abs(E).
%
% All arguments are vectorized over time: column k is time k (n_t columns). `rm_I` is not
% used: the current is computed from the states, the voltage and the inputs.
%
% See also Component.get_spring_node, fcn_I
    arguments (Input)
        rm_x     double  % States (n_x × n_t) in the order of `sv_x`.
        rm_V     double  % [pu] Bus voltage (2 × n_t) as `[real; imag]`.
        rm_I     double  % [pu] Current attributed to this component (2 × n_t); not used.
        rm_u     double  % Inputs (n_u × n_t) in the order of `sv_u`.
        rr_param double  % Dynamic parameters in the order of `sv_para`.
    end
    arguments (Output)
        cv_E   % [pu] Complex internal voltage phasor (1 × n_t).
        rv_P   % [pu] Active power at the internal node (1 × n_t).
        rv_Iq  % [pu] Reactive-current magnitude Q/|E| (1 × n_t).
        cv_I   % [pu] Complex current injected into the bus (1 × n_t), equal to `fcn_I`.
    end
    n_t  = size(rm_x, 2);
    cv_I = complex(zeros(1, n_t));
    for k = 1:n_t
        cv_I(k) = component.GFMInverter.Droop.fcn_I(0, rm_x(:,k), rm_V(:,k), rm_u(:,k), rr_param, 0);
    end
    cv_E  = [1, 1j]*rm_V + 1j*rr_param(1)*cv_I;
    cv_S  = cv_E .* conj(cv_I);
    rv_P  = real(cv_S);
    rv_Iq = imag(cv_S) ./ abs(cv_E);
end
