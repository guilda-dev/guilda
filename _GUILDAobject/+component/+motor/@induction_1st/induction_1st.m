classdef induction_1st < component.motor.abstract
% First-order induction motor model: the slip with the equivalent circuit in steady state.
%
% The rotor follows the torque balance and the electrical circuit is in steady state at
% each slip, so the motor is the impedance $Z(s)$ of the single-cage equivalent circuit.
% The base class component.motor.abstract gives the parameters, the inputs `T0` and
% `Bc`, the equilibrium and the conventions.
%
% **Dynamic model**
% The model is a dynamical system with state $x$ and input $u$, connected to its bus
% through the bus voltage $V$ and the current it injects. It has no output.
%
% **State variables** $x$ (`sv_x`)
% - `s` [pu]: Slip, $s = 1 - \omega_r$.
%
% **Input signals** $u$ (`sv_u`; the ports driven by local controllers and events)
% - `T0` [pu]: Load torque constant $T_0$.
% - `Bc` [pu]: Shunt susceptance at the motor terminal (positive: capacitive).
%
% **Equations** ($V$ is the complex bus voltage, $I$ the current that flows from the bus
% into the circuit, $\omega_r = 1 - s$)
% ```math
% 2H\dot{s} = T_m - T_e, \quad
% T_m = T_0\,(A\omega_r^2 + B\omega_r + C)\,\omega_r^m, \quad
% T_e = |I|^2\,\mathrm{Re}\,Z_p(s) = \frac{|I_r|^2 R_r}{s}
% ```
% ```math
% I = \frac{V}{Z(s)}, \quad Z(s) = R_s + jX_s + Z_p(s), \quad
% Z_p(s) = \frac{jX_m (R_r + jsX_r)}{R_r + js(X_m + X_r)}
% ```
% with $I_r$ the rotor current. $T_e$ is the air-gap power, the torque in per unit at
% synchronous speed. The current injected into the bus is $-I - jB_cV$. The rotor equation
% is Kundur Eq. 7.104, the load torque Eqs. 7.80 and 7.81 (with $\max(\omega_r, 0)^m$ for
% $\omega_r^m$, see component.motor.abstract), the circuit Fig. 7.7 and the torque-slip
% relation Eq. 7.55 (Kundur Sect. 7.2.2).
%
% This model is the simplified representation of Kundur Sect. 7.2.6 (p. 304): the rotor
% circuit transients are left out and the steady circuit sets the torque at each slip. The
% first-order model of Milano (Sect. 15.2.3) moves the magnetizing branch to the terminal
% (an approximate L-shaped circuit), so its values differ from those of this model.
%
% <@Citations>
% - P. Kundur, *Power System Stability and Control*. New York, NY, USA: McGraw-Hill, 1994,
%   Sect. 7.2, pp. 279–306, ISBN 0-07-035958-X.
% - F. Milano, *Power System Modelling and Scripting* (Power Systems). Berlin Heidelberg,
%   Germany: Springer, 2010, Sects. 15.2.1, 15.2.3, pp. 348–350, doi:
%   [10.1007/978-3-642-13669-6](https://doi.org/10.1007/978-3-642-13669-6).
%
% <@Examples>
% ```matlab
% net = PowerNetwork();
% bus = net.add_bus();
% im  = bus.add_component("motor-induction1", "P", -0.5, "Q", -0.2);
% im.sv_x                          % s
% im.tab_parameter.dynamics        % Rs, Xs, Xm, Rr, Xr, H, A, B, C, m
% ```
%
% See also component.motor.abstract, component.motor.induction_3rd, Bus.add_component

    properties (Constant) % Model definition
        key = "motor-induction1";  % Model key that selects this class in `Bus.add_component`.
        sv_x = "s";                % State names.
    end

    methods (Access={?Bus})
        function obj = induction_1st(index, parameter, varargin)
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
