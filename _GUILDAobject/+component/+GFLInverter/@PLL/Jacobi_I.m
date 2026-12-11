function [Cix, Div, Diu] = Jacobi_I(t, x, V, u, param, omega0)
% Calculate the Jacobians of the bus current.
%
% Analytic derivatives of `fcn_I`, I = ((Ed + j Eq) exp(1j theta) - V)/(re + j xe), with the
% current split as `[real; imag]`. The current does not depend on the input.
%
% See also fcn_I, Jacobi_dx
    arguments (Input)
        t      double        % [s] Time.
        x      double        % State vector in the order of `sv_x`.
        V      double        % [pu] Bus voltage as `[real; imag]`.
        u      double        % Input vector in the order of `sv_u`.
        param  double        % Dynamic parameters in the order of `sv_para`.
        omega0 (1,1) double  % [Hz] Network frequency (`get_Hz`).
    end
    arguments (Output)
        Cix  % Jacobian of the bus current `[real; imag]` with respect to `x`.
        Div  % Jacobian of the bus current `[real; imag]` with respect to `V` `[real; imag]`.
        Diu  % Jacobian of the bus current `[real; imag]` with respect to `u`.
    end
    c_Y  = 1/(param(1) + 1j*param(2));
    MY   = [real(c_Y), -imag(c_Y); imag(c_Y), real(c_Y)];   % multiplication by 1/Z
    c_R  = exp(1j*x(1));
    MR   = [real(c_R), -imag(c_R); imag(c_R), real(c_R)];   % rotation by theta
    c_Es = (x(5) + 1j*x(6))*c_R;
    Cix = [MY*[-imag(c_Es); real(c_Es)], zeros(2,3), MY*MR];
    Div = -MY;
    Diu = zeros(2, 2);
end
