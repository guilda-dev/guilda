classdef induction_3rd < component.motor.abstract
% Third-order induction motor model: the slip and the transient voltage behind the transient reactance.
%
% The single-cage model with the stator transients neglected: the rotor follows the
% torque balance and the transient voltage $E' = E'_r + jE'_i$ (network frame) follows the
% rotor circuit. The base class component.motor.abstract gives the parameters, the inputs
% `T0` and `Bc`, the equilibrium and the conventions. In steady state the model is the
% circuit of `induction_1st`.
%
% **Dynamic model**
% The model is a dynamical system with state $x$ and input $u$, connected to its bus
% through the bus voltage $V$ and the current it injects. It has no output.
%
% **State variables** $x$ (`sv_x`)
% - `s` [pu]: Slip, $s = 1 - \omega_r$.
% - `Er` [pu]: Real part of the transient voltage $E'$ in the network frame.
% - `Ei` [pu]: Imaginary part of the transient voltage $E'$ in the network frame.
%
% **Input signals** $u$ (`sv_u`; the ports driven by local controllers and events)
% - `T0` [pu]: Load torque constant $T_0$.
% - `Bc` [pu]: Shunt susceptance at the motor terminal (positive: capacitive).
%
% **Equations** ($V$ is the complex bus voltage, $I = I_r + jI_i$ the current that flows
% from the bus into the motor, $\omega_b = 2\pi\omega_0$ with $\omega_0$ the network
% frequency `get_Hz()`, $\omega_r = 1 - s$)
% ```math
% \left\{
% \begin{aligned}
% 2H\dot{s} &= T_m - T_e \\
% \dot{E}'_r &= -\frac{1}{T'_0}\left[E'_r + (X_0 - X')\,I_i\right] + \omega_b s E'_i \\
% \dot{E}'_i &= -\frac{1}{T'_0}\left[E'_i - (X_0 - X')\,I_r\right] - \omega_b s E'_r
% \end{aligned}
% \right.
% ```
% with
% ```math
% V = E' + (R_s + jX')\,I, \quad T_e = \mathrm{Re}(E'\bar{I}), \quad
% T_m = T_0\,(A\omega_r^2 + B\omega_r + C)\,\omega_r^m
% ```
% ```math
% X' = X_s + \frac{X_m X_r}{X_m + X_r}, \quad X_0 = X_s + X_m, \quad
% T'_0 = \frac{X_r + X_m}{\omega_b R_r}
% ```
% The current injected into the bus is $-I - jB_cV$. In complex form the rotor equation is
% $T'_0\dot{E}' = -E' + j(X_0 - X')I - j\omega_b s T'_0 E'$; at $\dot{E}' = 0$ it gives
% $V/I = Z(s)$ of the steady circuit.
%
% The equations are those of Kundur Sect. 7.2.6: the transient voltage and the stator
% current (Eqs. 7.94–7.98), the rotor circuit (Eqs. 7.99–7.100), $X'$ (Eq. 7.97), $T'_0$
% (Eq. 7.101), $X_0$ (Eq. 7.102), the motion (Eq. 7.104, Eq. 7.79 with the time in seconds)
% and the torque (Eq. 7.105); the load torque is the product of Eqs. 7.80 and 7.81 (with
% $\max(\omega_r, 0)^m$ for $\omega_r^m$, see component.motor.abstract). Kundur's $v'_d$, $v'_q$,
% $i_{ds}$, $i_{qs}$ are $E'_r$, $E'_i$, $I_r$, $I_i$ here, his $X_s$ of Sect. 7.2.6 is
% $X_0$, and his $p\theta_r$ is $\omega_b s$. The names here differ on purpose: Kundur also
% uses $X_s$ for the stator leakage reactance, and r, i (the network frame) avoid confusion
% with the d, q axes of a generator rotor.
%
% <@Citations>
% - P. Kundur, *Power System Stability and Control*. New York, NY, USA: McGraw-Hill, 1994,
%   Sect. 7.2, pp. 279–306, ISBN 0-07-035958-X.
% - F. Milano, *Power System Modelling and Scripting* (Power Systems). Berlin Heidelberg,
%   Germany: Springer, 2010, Sects. 15.2.1, 15.2.4, pp. 348–351, doi:
%   [10.1007/978-3-642-13669-6](https://doi.org/10.1007/978-3-642-13669-6).
% - F. Milano, PSAT: Power System Analysis Toolbox, induction motor model (order III),
%   [https://github.com/Sinan81/PSAT](https://github.com/Sinan81/PSAT) (accessed 2026-12-11).
%
% <@Examples>
% ```matlab
% net = PowerNetwork();
% bus = net.add_bus();
% im  = bus.add_component("motor-induction3", "P", -0.5, "Q", -0.2);
% im.sv_x                          % s, Er, Ei
% im.tab_parameter.dynamics        % Rs, Xs, Xm, Rr, Xr, H, A, B, C, m
% ```
%
% See also component.motor.abstract, component.motor.induction_1st, Bus.add_component

    properties (Constant) % Model definition
        key = "motor-induction3";   % Model key that selects this class in `Bus.add_component`.
        sv_x = ["s";"Er";"Ei"];     % State names.
    end

    methods (Access={?Bus})
        function obj = induction_3rd(index, parameter, varargin)
            % Create the motor; called through `Bus.add_component` and `Bus.replace_component`.
            arguments (Input)
                index      % Number of the tag: the tag is the bus tag + "IM" + index.
                parameter  % Dynamic parameters: a table, a struct, a name in parameter.csv, or NaN for its first row.
            end
            arguments (Input, Repeating)
                varargin  % Options of Bus.add_component, passed on to Component.
            end
            arguments (Output)
                obj  % Induction motor object.
            end
            obj@component.motor.abstract(index, parameter, varargin{:})
        end
    end

    methods (Static)
        dx = fcn_dx(t, x, V, u, param, omega0)
        I  = fcn_I(t, x, V, u, param, omega0)
        M  = fcn_Mass(t, x, V, u, param, omega0)
        [Axx,Bxv,Bxu] = Jacobi_dx(t, x, V, u, param, omega0)
        [Cix,Div,Diu] = Jacobi_I(t, x, V, u, param, omega0)
    end
end
