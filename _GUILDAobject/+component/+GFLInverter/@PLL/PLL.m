classdef PLL < component.GFLInverter.abstract
% Grid-following inverter with a phase-locked loop and inner current control loops.
%
% The positive-sequence model of the generic converter model REGC_C of WECC and EPRI
% (Fig. 4-3 of EPRI 3002027129). A phase-locked loop (PLL) with a PI controller tracks the
% angle of the bus voltage. In the dq frame of the PLL, PI controllers of the d and q
% currents (`Ip`, `Iq`, measured from the network solution) give the current that the
% inverter wants to inject, and the inverter sets the voltage $E$ that drives that current
% through its source impedance `re` + j`xe` (the voltage feedforward and decoupling of an
% inner current loop). $E$ follows that voltage with the first-order lag `Te` (the firing
% delay of the converter), and the inverter is the voltage source $E$ behind `re` + j`xe`.
% The current commands `Ipcmd`, `Iqcmd` are inputs (in REGC_C they come from the
% electrical controls REEC). The PLL frequency, the current loops and the source voltage
% are states, so the model shows the interactions of the PLL and the current loops with a
% weak network. The dc side and the outer loops are not modeled.
%
% The dq frame of the PLL has its d axis at the angle `theta` of the network reference
% frame, which rotates at the network frequency. When the PLL is locked, `Vtq` = 0 and
% `Ip`, `Iq` are the active and reactive parts of the current: P = |V| Ip and Q = -|V| Iq
% (Iq < 0 injects reactive power, as the q component of REGC_C).
%
% The current limit acts on the outputs of the current PI controllers: with `dqflag` = 0
% (Q priority) the q current is limited to [-`Imax`, `Imax`] and the d current to the rest
% of the circle, ±sqrt(`Imax`^2 - Iq^2); with `dqflag` = 1 (P priority) the other way
% round. The PLL frequency deviation is limited to [`wmin`, `wmax`]. The integrators of
% the limited PI controllers are non-windup: their rate is clipped to $K$ times the
% distance of the PI output from its limits ($K$ = 1000 1/s), so the PI output stops at a
% limit within about 1 ms. The linearization (`get_sys`) is meaningful only where no limit
% is active; there the Jacobians are analytic, elsewhere finite differences.
%
% The equilibrium takes the power-flow solution: `theta` is the angle of the bus voltage,
% the PLL integrator is 0, the current commands and the current integrators are the dq
% current of the power flow, and E = V + (`re` + j`xe`) I in the PLL frame
% (`get_equilibrium`). It is not an equilibrium when |I| > `Imax`.
%
% Not modeled from REGC_C: the active current rate limit after a fault (`rrpwr`), the
% rate limits of the reactive current (`iqrmax`, `iqrmin`), the voltage filter `Tfltr` and
% the freezing of the PLL at low voltage (`vdip`): the PLL keeps tracking at any voltage.
%
% **Dynamic model**
% The model is a dynamical system with state $x$, input $u$ and output $y$, connected
% to its bus through the bus voltage $V$ and the current $I$ it injects.
%
% **State variables** $x$ (`sv_x`)
% - `theta` [rad]: Angle of the d axis of the PLL in the network reference frame ($\theta$).
% - `xPLL` [rad/s]: Integrator of the PI controller of the PLL.
% - `xIp` [pu]: Integrator of the PI controller of the d current.
% - `xIq` [pu]: Integrator of the PI controller of the q current.
% - `Ed` [pu]: d component of the source voltage in the PLL frame.
% - `Eq` [pu]: q component of the source voltage in the PLL frame.
%
% **Input signals** $u$ (`sv_u`; the ports driven by local controllers)
% - `Ipcmd` [pu]: d (active) current command.
% - `Iqcmd` [pu]: q current command (negative to inject reactive power).
%
% **Output signals** $y$ (`sv_y`; read by local controllers)
% - `P` [pu]: Active power injected into the bus.
% - `Q` [pu]: Reactive power injected into the bus.
% - `Vt` [pu]: Magnitude of the bus voltage.
% - `Ip` [pu]: d current in the PLL frame.
% - `Iq` [pu]: q current in the PLL frame.
% - `dwPLL` [rad/s]: Frequency deviation of the PLL from the network frequency.
%
% **Parameters** (`sv_para`, the columns of `tab_parameter.dynamics`)
% - `re` [pu]: Source resistance.
% - `xe` [pu]: Source reactance.
% - `Te` [s]: Time constant of the firing delay of the converter (0: no delay).
% - `Kip` [pu/pu]: Proportional gain of the current PI controllers.
% - `Kii` [pu/(pu s)]: Integral gain of the current PI controllers.
% - `Kppll` [(rad/s)/pu]: Proportional gain of the PLL.
% - `Kipll` [(rad/s)/(pu s)]: Integral gain of the PLL.
% - `wmax` [rad/s]: Upper limit of the PLL frequency deviation.
% - `wmin` [rad/s]: Lower limit of the PLL frequency deviation.
% - `Imax` [pu]: Maximum current.
% - `dqflag` [-]: Priority of the current limit: 0 for Q priority, 1 for P priority.
%
% **Equations** ($V_{td} + jV_{tq} = V e^{-j\theta}$ and $I_p + jI_q = I e^{-j\theta}$ are the bus
% voltage and the current in the PLL frame, $Z = r_e + jx_e$; $\mathrm{sat}$ clips to the limits of
% the class description, and the rate of each integrator is clipped to $K$ times the distance of
% its PI output from its limits, $K$ = 1000 1/s)
% ```math
% \left\{
% \begin{aligned}
% \dot{\theta} &= \mathrm{sat}_{[\omega_\min,\omega_\max]}\!\left(K_{ppll} V_{tq} + x_\mathrm{PLL}\right),
%   \quad \dot{x}_\mathrm{PLL} = K_{ipll} V_{tq} \\
% \dot{x}_{Ip} &= K_{ii} (I_{pcmd} - I_p), \quad \dot{x}_{Iq} = K_{ii} (I_{qcmd} - I_q) \\
% T_e \dot{E}_{dq} &= V_{td} + jV_{tq} + Z \left( i_p + j i_q \right) - E_{dq}
% \end{aligned}
% \right.
% ```
% with
% ```math
% \begin{aligned}
% i_p + j i_q &= \mathrm{sat}\!\left(K_{ip} (I_{pcmd} - I_p) + x_{Ip} + j\left(K_{ip} (I_{qcmd} - I_q) + x_{Iq}\right)\right) \\
% E_{dq} &= E_d + jE_q, \quad I = \frac{E_{dq} e^{j\theta} - V}{Z}
% \end{aligned}
% ```
%
% <@Citations>
% - EPRI, "Model user guide for generic renewable energy system models," Electric Power
%   Research Institute, Palo Alto, CA, USA, Rep. 3002027129, 2023, Sect. 4.1, Fig. 4-3 and
%   Table 4-2.
% - D. Ramasubramanian, X. Wang, S. Goyal, M. Dewadasa, Y. Li, R. J. O'Keefe, and P. F. Mayer,
%   "Parameterization of generic positive sequence models to represent behavior of inverter
%   based resources in low short circuit scenarios," *Electr. Power Syst. Res.*, vol. 213,
%   Art. no. 108616, 2022, doi: [10.1016/j.epsr.2022.108616](https://doi.org/10.1016/j.epsr.2022.108616).
% - T. Xue, M. Zhao, Z. Javid, X. Chen, and I. Kocar, "A complete internal voltage-based RMS
%   model of grid-connected VSC for weak grid instability studies," in *Proc. 8th Int. Conf.
%   Power Energy Syst. Appl. (ICoPESA)*, 2024, pp. 85-90, doi:
%   [10.1109/ICOPESA61191.2024.10743601](https://doi.org/10.1109/ICOPESA61191.2024.10743601).
% - M. G. Taul, X. Wang, P. Davari, and F. Blaabjerg, "An overview of assessment methods
%   for synchronization stability of grid-connected converters under severe symmetrical
%   grid faults," *IEEE Trans. Power Electron.*, vol. 34, no. 10, pp. 9655-9670, 2019, doi:
%   [10.1109/TPEL.2019.2892142](https://doi.org/10.1109/TPEL.2019.2892142).
%
% <@Examples>
% ```matlab
% net = PowerNetwork();
% bus = net.add_bus();
% gfl = bus.add_component("gfl-pll", "P", 0.8, "Q", 0.1);
% gfl.sv_x                          % theta, xPLL, xIp, xIq, Ed, Eq
% gfl.tab_parameter.dynamics        % re, xe, Te, Kip, Kii, ...
% gfl.tab_parameter.dynamics.Imax = 1.2;
% ```
%
% See also component.GFLInverter.abstract, component.GFLInverter.Static, component.GFMInverter.Droop, Bus.add_component

    properties (Constant) % Model definition
        key = "gfl-pll";                                                   % Model key that selects this class in `Bus.add_component`.
        sv_x = ["theta";"xPLL";"xIp";"xIq";"Ed";"Eq"];                     % State names.
        sv_u = ["Ipcmd";"Iqcmd"];                                          % Input port names.
        sv_y = ["P";"Q";"Vt";"Ip";"Iq";"dwPLL"];                           % Output names read by local controllers.
        sv_para = ["re","xe","Te","Kip","Kii","Kppll","Kipll","wmax","wmin","Imax","dqflag"]  % Dynamic parameter names.
    end

    methods (Access={?Bus})
        function obj = PLL(index, parameter, varargin)
            % Create the inverter; called through `Bus.add_component` and `Bus.replace_component`.
            %
            % `parameter` selects the dynamic parameters as for the grid-forming inverters
            % (`component.GFMInverter.abstract`): a table with the columns of `sv_para`, a
            % struct with some of them (the rest from the first row of parameter.csv), a
            % name in the column `Name` of parameter.csv, or anything else for its first row.
            arguments (Input)
                index      % Number of the tag: the tag is the bus tag + "GFL" + index.
                parameter  % Dynamic parameters: a table, a struct, a name in parameter.csv ("XueICoPESA2024"), or NaN for its first row.
            end
            arguments (Input, Repeating)
                varargin  % Options of Bus.add_component, passed on to Component.
            end
            arguments (Output)
                obj  % Grid-following inverter object.
            end
            obj@component.GFLInverter.abstract(string(index), varargin{:})

            if istable(parameter)
                mp = parameter;
                s_source = "the given table";
            else
                dataset  = readtable(fullfile(fileparts(mfilename("fullpath")), "parameter.csv"), "TextType", "string");
                s_source = "parameter.csv";
                if isstruct(parameter)
                    % the given fields over the first row; a missing field or NaN keeps that row's value
                    mp = dataset(1,:);
                    sv_field = setdiff(string(fieldnames(parameter)), "ParameterID", "stable");
                    sv_bad   = setdiff(sv_field, string(obj.sv_para), "stable");
                    if ~isempty(sv_bad)
                        error(msg("GUILDA:Component:UnknownParameter", char(strjoin(sv_bad(:)', ", ")), ...
                              char(obj.s_tag), char(strjoin(string(obj.sv_para(:))', ", "))))
                    end
                    for s_field = sv_field'
                        v = parameter.(s_field);
                        if ~(isnumeric(v) && isscalar(v) && isnan(v))
                            mp.(s_field) = v;
                        end
                    end
                    s_source = "the given struct and parameter.csv";
                elseif ischar(parameter) || isstring(parameter)
                    sv_name = reshape(dataset.Name, [], 1);
                    s_name  = string(parameter);
                    if ~isscalar(s_name) || ~ismember(s_name, sv_name)
                        error(msg("GUILDA:Component:UnknownParameter", char(strjoin(s_name(:)', ", ")), ...
                              char(obj.s_tag), char(strjoin(sv_name', ", "))))
                    end
                    mp = dataset(s_name==sv_name,:);
                else
                    mp = dataset(1,:);
                end
            end

            sv_miss = setdiff(string(obj.sv_para), string(mp.Properties.VariableNames), "stable");
            if ~isempty(sv_miss)
                error(msg("GUILDA:Component:MissingParameter", char(strjoin(sv_miss(:)', ", ")), ...
                          char(obj.s_tag), char(s_source)))
            end
            obj.a_Parameter{cellfun(@(p) p.s_tag=="dynamics", obj.a_Parameter)} = Parameter(obj, "dynamics", table2struct(mp(:,obj.sv_para)));
        end
    end

    methods
        [rv_Xequilibrium, rv_Uequilibrium] = get_equilibrium(obj, c_V, c_I, r_P, r_Q)
        PQ = getCompPQ(obj, x, V, u, param)
    end

    methods (Static)
        [dx, l_limited] = fcn_dx(t, x, V, u, param, omega0)
        I  = fcn_I(t, x, V, u, param, omega0)
        y  = fcn_Y(t, x, V, param, omega0)
        M  = fcn_Mass(t, x, V, u, param, omega0)
        [Axx,Bxv,Bxu] = Jacobi_dx(t,x,V,u,param,omega0);
        [Cyx,Dyv] = Jacobi_Y(t,x,V,param,omega0);
        [Cix,Div,Diu] = Jacobi_I(t,x,V,u,param,omega0);
        [cv_E, rv_P, rv_Iq, cv_I] = get_spring_node(rm_x, rm_V, rm_I, rm_u, rr_param)
    end
end
