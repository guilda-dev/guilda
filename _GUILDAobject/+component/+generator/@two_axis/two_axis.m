classdef two_axis < component.generator.abstract
% Two-axis generator model: swing equation with d- and q-axis transient dynamics.
%
% The rotor follows the swing equation, and the internal voltages `Eq` and `Ed`
% follow the field circuit and the q-axis damper circuit.
%
% **Dynamic model**
% The model is a dynamical system with state $x$, input $u$ and output $y$, connected
% to its bus through the bus voltage $V$ and the current $I$ it injects.
%
% **State variables** $x$ (`sv_x`)
% - `delta` [rad]: Rotor angle in the network reference frame.
% - `omega` [pu]: Rotor speed deviation from the network frequency.
% - `Eq` [pu]: q-axis internal voltage behind the transient reactance.
% - `Ed` [pu]: d-axis internal voltage behind the transient reactance.
%
% **Input signals** $u$ (`sv_u`; the ports driven by local controllers)
% - `Pmech` [pu]: Mechanical power (governor output).
% - `Vfield` [pu]: Field voltage (AVR output).
%
% **Output signals** $y$ (`sv_y`; read by local controllers)
% - `omega` [pu]: Rotor speed deviation from the network frequency.
% - `Ifield` [pu]: Field current, the right-hand side of the `Eq` equation without `Vfield`
%   (`Ifield = Vfield - Td'*dEq/dt`; textbook (5.30)). An AVR_ST1 reads it for its
%   output limit `gamma_max*|V| - k0*Ifield`.
%
% **Parameters** (`sv_para`, the columns of `tab_parameter.dynamics`)
% - `M` [s]: Inertia constant (`M = 2H`).
% - `D` [pu]: Damping coefficient.
% - `Xd` [pu]: d-axis synchronous reactance.
% - `Xd_p` [pu]: d-axis transient reactance.
% - `Xq` [pu]: q-axis synchronous reactance.
% - `Xq_p` [pu]: q-axis transient reactance.
% - `Td_p` [s]: d-axis open-circuit transient time constant.
% - `Tq_p` [s]: q-axis open-circuit transient time constant.
%
% **Equations** ($\omega_0$ is the network frequency `get_Hz()`; $V_d$, $V_q$, $I_d$, $I_q$
% are the bus voltage and current in the rotor dq frame; a prime marks a transient
% quantity, e.g. $X_d'$ is `Xd_p`)
% ```math
% \left\{
% \begin{aligned}
% \dot{\delta} &= 2\pi\omega_0\,\omega \\
% M\dot{\omega} &= -D\,\omega - P + P_\mathrm{mech} \\
% T_{d}'\dot{E}_q &= -E_q - (X_d - X_d')\,I_d + V_\mathrm{field} \\
% T_{q}'\dot{E}_d &= -E_d + (X_q - X_q')\,I_q
% \end{aligned}
% \right.
% ```
% with
% ```math
% I_d = \frac{E_q - V_q}{X_d'}, \quad I_q = \frac{V_d - E_d}{X_q'}, \quad P = V_d I_d + V_q I_q
% ```
%
% <@Citations>
% - P. W. Sauer, M. A. Pai, and J. H. Chow, *Power System Dynamics and Stability: With
%   Synchrophasor Measurement and Power System Toolbox*, 2nd ed. Hoboken, NJ, USA:
%   Wiley-IEEE Press, 2017, Sect. 5.4, pp. 81–83, doi:
%   [10.1002/9781119355755](https://doi.org/10.1002/9781119355755).
% - F. Milano, *Power System Modelling and Scripting* (Power Systems). Berlin Heidelberg,
%   Germany: Springer, 2010, Sect. 15.1.6, p. 334, doi:
%   [10.1007/978-3-642-13669-6](https://doi.org/10.1007/978-3-642-13669-6).
%
% <@Examples>
% ```matlab
% net = PowerNetwork();
% bus = net.add_bus();
% gen = bus.add_component("gen-2axis", "P", 0.5);
% gen.sv_x                          % delta, omega, Eq, Ed
% gen.tab_parameter.dynamics        % M, D, Xd, Xd_p, ...
% gen.add_local_controller("avr-ST1")
% ```
%
% See also component.generator.abstract, Bus.add_component

    properties (Constant) % Model definition
        key = "gen-2axis";                                         % Model key that selects this class in `Bus.add_component`.
        sv_x = ["delta";"omega";"Eq";"Ed"];                        % State names.
        sv_u = ["Pmech";"Vfield"];                                 % Input port names.
        sv_y = ["omega";"Ifield"];                                 % Output names read by local controllers.
        sv_para = ["M","D","Xd","Xd_p","Xq","Xq_p","Td_p","Tq_p"]  % Dynamic parameter names.
    end        

    methods (Access={?Bus})
        function obj = two_axis(index, parameter, varargin)
            % Create the generator; called through `Bus.add_component` and `Bus.replace_component`.
            arguments (Input)
                index      % Number of the tag: the tag is the bus tag + "SG" + index.
                parameter  % Dynamic parameters: a table, a struct, a name in parameter.csv ("NGT2", "NGT6", "NGT8"), or NaN for its first row.
            end
            arguments (Input, Repeating)
                varargin  % Options of Bus.add_component, passed on to Component.
            end
            arguments (Output)
                obj  % Generator object.
            end
            obj@component.generator.abstract(index, parameter, varargin{:})
        end
    end
       
    methods        
        [rv_Xequilibrium, rv_Uequilibrium] = get_equilibrium(obj, c_V, c_I, r_P, r_Q)        
        sct_hessian = get_hessian(obj, x, V, u)

    end        

    methods
        dx = fcn_dx(obj, t, x, V, u, para, omega0)
        I  = fcn_I(obj, t, x, V, u, para, omega0)
        y  = fcn_Y(obj, t, x, V, para, omega0)
        M  = fcn_Mass(obj, t, x, V, u, para, omega0)        
    end

    methods (Static)        
        [cv_E, rv_P, rv_Iq, cv_I] = get_spring_node(rm_x, rm_V, rm_I, rm_u, rr_param)
        [Axx,Bxv,Bxu] = Jacobi_dx(t,x,V,u,param,omega0);
        [Cyx,Dyv] = Jacobi_Y(t,x,V,param,omega0);
        [Cix,Div,Diu] = Jacobi_I(t,x,V,u,param,omega0);
    end

end
