classdef Droop < component.GFMInverter.abstract
% Grid-forming inverter with P-f and Q-V droop control, power limiting and fault current limiting.
%
% The positive-sequence model of droop-controlled grid-forming inverters of Du et al.
% (2024), which is also the WECC generic model REGFM_A1 with the internal-voltage droop
% (`VFlag = 0`). The inverter is a voltage source $E_\mathrm{droop}\angle\delta$ behind the
% coupling reactance `XL`. The measured powers pass through first-order low-pass filters.
% The P-f droop sets the frequency of the source and so the rate of its angle in the
% network reference frame, and the Q-V droop sets its magnitude. Anti-windup PI
% controllers change the frequency when the filtered active power leaves
% [`Pmin`, `Pmax`] and the voltage when the filtered reactive power leaves [`Qmin`,
% `Qmax`]. The inner voltage and current loops, the filter capacitor and the dc side are
% not modeled.
%
% The fault current limiting is algebraic: when the current of the droop voltage exceeds
% `Imax`, a virtual resistor $R_e$ in series with `XL` keeps the magnitude of the current
% at `Imax` (Fig. 9 of the paper). The model switches back to the droop voltage by itself
% when the current falls below `Imax`. $R_e$ is rounded near the switch so that the
% implicit solvers can follow it (`fcn_I`): the current may exceed `Imax` by 0.05 %. The linearization (`get_sys`) is meaningful only at
% a point where the current is below `Imax`; at a limited point the Jacobians of the
% current are finite differences. The integrators of the power limiting are non-windup:
% their rate is clipped to $K$ times the distance to the limits of their interval
% ($K$ = 1000 1/s), so they stop at a limit within about 1 ms. At the equilibrium they
% sit at their limit 0, and each gives the eigenvalue $-K$ that does not couple to the rest.
%
% The equilibrium takes the power-flow solution: the angle and magnitude of the source
% from $V + jX_L I$, `Pset` = $P$, `Vset` = $E + m_q Q$ (the reactive power set point is 0,
% as `QVFlag = 1` of REGFM_A1) and the integrators at 0 when P and Q are within their
% limits. Outside a limit the integrator of that limit stands at its saturation and the
% set point absorbs it (`get_equilibrium`). It is not an equilibrium when |I| > `Imax`.
%
% **Dynamic model**
% The model is a dynamical system with state $x$, input $u$ and output $y$, connected
% to its bus through the bus voltage $V$ and the current $I$ it injects.
%
% **State variables** $x$ (`sv_x`)
% - `delta` [rad]: Angle of the droop voltage in the network reference frame ($\delta_\mathrm{droop}$).
% - `Pf` [pu]: Filtered active power supplied to the bus.
% - `Qf` [pu]: Filtered reactive power supplied to the bus.
% - `xPmax` [pu]: Integrator of the active power limiting above `Pmax` (in [`wLLim`, 0]).
% - `xPmin` [pu]: Integrator of the active power limiting below `Pmin` (in [0, `wHLim`]).
% - `xQmax` [pu]: Integrator of the reactive power limiting above `Qmax` (in [`VLLim`, 0]).
% - `xQmin` [pu]: Integrator of the reactive power limiting below `Qmin` (in [0, `VHLim`]).
%
% **Input signals** $u$ (`sv_u`; the ports driven by local controllers)
% - `Pset` [pu]: Active power set point of the P-f droop.
% - `Vset` [pu]: Voltage set point of the Q-V droop (the droop voltage at zero reactive power).
%
% **Output signals** $y$ (`sv_y`; read by local controllers)
% - `Pf` [pu]: Filtered active power supplied to the bus.
% - `Qf` [pu]: Filtered reactive power supplied to the bus.
%
% The frequency deviation $\Delta f/f_0 = m_p (P_\mathrm{set} - P_f) + \Delta\omega$ is not an
% output, because it depends on the input `Pset` and an output takes no input.
%
% **Parameters** (`sv_para`, the columns of `tab_parameter.dynamics`)
% - `XL` [pu]: Coupling reactance.
% - `mp` [pu]: P-f droop gain.
% - `mq` [pu]: Q-V droop gain.
% - `T` [s]: Time constant of the low-pass filters of P and Q (0: no filter).
% - `Pmax` [pu]: Upper limit of the active power.
% - `Pmin` [pu]: Lower limit of the active power.
% - `kpP` [pu]: Proportional gain of the active power limiting.
% - `kiP` [pu/s]: Integral gain of the active power limiting.
% - `wLLim` [pu]: Lower limit (negative) of the frequency change above `Pmax`.
% - `wHLim` [pu]: Upper limit (positive) of the frequency change below `Pmin`.
% - `Qmax` [pu]: Upper limit of the reactive power.
% - `Qmin` [pu]: Lower limit of the reactive power.
% - `kpQ` [pu]: Proportional gain of the reactive power limiting.
% - `kiQ` [pu/s]: Integral gain of the reactive power limiting.
% - `VLLim` [pu]: Lower limit (negative) of the voltage change above `Qmax`.
% - `VHLim` [pu]: Upper limit (positive) of the voltage change below `Qmin`.
% - `Imax` [pu]: Maximum magnitude of the current.
%
% **Equations** ($\omega_0$ is the network frequency `get_Hz()`; $P + jQ = V\overline{I}$ is the
% power supplied to the bus; $\mathrm{sat}_{[a,b]}$ clips to $[a, b]$, and the rate of each
% integrator $x_\ast \in [a, b]$ is clipped to $[K(a - x_\ast), K(b - x_\ast)]$, $K$ = 1000 1/s)
% ```math
% \left\{
% \begin{aligned}
% \dot{\delta} &= 2\pi\omega_0 \left( m_p (P_\mathrm{set} - P_f) + \Delta\omega \right) \\
% T\dot{P}_f &= P - P_f, \quad T\dot{Q}_f = Q - Q_f \\
% \dot{x}_{P\max} &= k_{iP} (P_\max - P_f), \quad \dot{x}_{P\min} = k_{iP} (P_\min - P_f) \\
% \dot{x}_{Q\max} &= k_{iQ} (Q_\max - Q_f), \quad \dot{x}_{Q\min} = k_{iQ} (Q_\min - Q_f)
% \end{aligned}
% \right.
% ```
% with
% ```math
% \begin{aligned}
% \Delta\omega &= \mathrm{sat}_{[\omega_\mathrm{LLim},0]}\!\left(k_{pP}(P_\max - P_f) + x_{P\max}\right)
%   + \mathrm{sat}_{[0,\omega_\mathrm{HLim}]}\!\left(k_{pP}(P_\min - P_f) + x_{P\min}\right) \\
% \Delta V &= \mathrm{sat}_{[V_\mathrm{LLim},0]}\!\left(k_{pQ}(Q_\max - Q_f) + x_{Q\max}\right)
%   + \mathrm{sat}_{[0,V_\mathrm{HLim}]}\!\left(k_{pQ}(Q_\min - Q_f) + x_{Q\min}\right) \\
% E_\mathrm{droop} &= V_\mathrm{set} - m_q Q_f + \Delta V, \quad
% I_0 = \frac{E_\mathrm{droop} e^{j\delta} - V}{jX_L} \\
% I &= \begin{cases} I_0 & |I_0| \le I_\max \\
%   \dfrac{E_\mathrm{droop} e^{j\delta} - V}{R_e + jX_L}, \quad
%   R_e \approx \sqrt{\dfrac{|E_\mathrm{droop} e^{j\delta} - V|^2}{I_\max^2} - X_L^2} & |I_0| > I_\max
% \end{cases}
% \end{aligned}
% ```
%
% <@Citations>
% - W. Du, Q. H. Nguyen, S. Wang, J. Kim, Y. Liu, S. Zhu, F. K. Tuffner, and Z. Huang,
%   "Positive-sequence modeling of droop-controlled grid-forming inverters for transient
%   stability simulation of transmission systems," *IEEE Trans. Power Del.*, vol. 39,
%   no. 3, 2024, doi: [10.1109/TPWRD.2024.3376245](https://doi.org/10.1109/TPWRD.2024.3376245).
% - W. Du et al., "Model specification of droop-controlled, grid-forming inverters
%   (REGFM_A1)," Pacific Northwest National Laboratory, Richland, WA, USA, PNNL-35110, 2023,
%   doi: [10.2172/2229442](https://doi.org/10.2172/2229442).
%
% <@Examples>
% ```matlab
% net = PowerNetwork();
% bus = net.add_bus();
% gfm = bus.add_component("gfm-droop", "P", 0.6);
% gfm.sv_x                          % delta, Pf, Qf, xPmax, xPmin, xQmax, xQmin
% gfm.tab_parameter.dynamics        % XL, mp, mq, T, Pmax, ...
% gfm.tab_parameter.dynamics.Imax = 1.5;
% ```
%
% See also component.GFMInverter.abstract, component.GFMInverter.VSG_classical, Bus.add_component

    properties (Constant) % Model definition
        key = "gfm-droop";                                                 % Model key that selects this class in `Bus.add_component`.
        sv_x = ["delta";"Pf";"Qf";"xPmax";"xPmin";"xQmax";"xQmin"];        % State names.
        sv_u = ["Pset";"Vset"];                                            % Input port names.
        sv_y = ["Pf";"Qf"];                                                % Output names read by local controllers.
        sv_para = ["XL","mp","mq","T","Pmax","Pmin","kpP","kiP","wLLim","wHLim", ...
                   "Qmax","Qmin","kpQ","kiQ","VLLim","VHLim","Imax"]       % Dynamic parameter names.
    end

    methods (Access={?Bus})
        function obj = Droop(index, parameter, varargin)
            % Create the inverter; called through `Bus.add_component` and `Bus.replace_component`.
            arguments (Input)
                index      % Number of the tag: the tag is the bus tag + "GFM" + index.
                parameter  % Dynamic parameters: a table, a struct, a name in parameter.csv ("DuTPWRD2024"), or NaN for its first row.
            end
            arguments (Input, Repeating)
                varargin  % Options of Bus.add_component, passed on to Component.
            end
            arguments (Output)
                obj  % Grid-forming inverter object.
            end
            obj@component.GFMInverter.abstract(index, parameter, varargin{:})
        end
    end

    methods
        [rv_Xequilibrium, rv_Uequilibrium] = get_equilibrium(obj, c_V, c_I, r_P, r_Q)
        PQ = getCompPQ(obj, x, V, u, param)
    end

    methods (Static)
        dx = fcn_dx(t, x, V, u, param, omega0)
        [I, l_limited] = fcn_I(t, x, V, u, param, omega0)
        y  = fcn_Y(t, x, V, param, omega0)
        M  = fcn_Mass(t, x, V, u, param, omega0)
        [Axx,Bxv,Bxu] = Jacobi_dx(t,x,V,u,param,omega0);
        [Cyx,Dyv] = Jacobi_Y(t,x,V,param,omega0);
        [Cix,Div,Diu] = Jacobi_I(t,x,V,u,param,omega0);
        [cv_E, rv_P, rv_Iq, cv_I] = get_spring_node(rm_x, rm_V, rm_I, rm_u, rr_param)
    end
end
