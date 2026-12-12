classdef (Sealed = true) TGOV1 < controller.governor.abstract
% Steam turbine-governor TGOV1 of the standard model libraries (PSS/E, PowerWorld, PSLF).
% The simplest steam turbine-governor model in common use: the droop `R`, the main steam
% control valve with its time constant `T1` and limits `VMAX`, `VMIN`, and one lead-lag
% `(1+T2*s)/(1+T3*s)` for the steam through the reheater and the turbine stages
% (`T2/T3` is the fraction of the power of the high-pressure stage, `T3` the reheater
% time constant). It observes the speed deviation of the generator and drives its
% mechanical power input.
%
% **Dynamic model**
% The controller is a dynamical system with state $x$, input $u$ and output $y$.
%
% **State variables** $x$ (`sv_x`, in pu of the rated MW)
% - `Pv`: Valve position.
% - `Prh`: State of the lead-lag (the output of the reheater).
%
% **Input signals** $u$ (`sv_u`)
% - `omega` [pu]: Speed deviation of the generator.
% - `Pref` [pu of the rated MW]: Load reference, kept at its equilibrium `R*Pv`.
%
% **Output signals** $y$ (`sv_y`)
% - `Pmech` [pu on the system base]: Mechanical power, the `Pmech` input of the generator.
%
% **Equations**
% ```math
% \left\{
% \begin{aligned}
% T_1\dot{P}_\mathrm{v} &= \frac{P_\mathrm{ref} - \omega}{R} - P_\mathrm{v} \\
% T_3\dot{P}_\mathrm{rh} &= P_\mathrm{v} - P_\mathrm{rh}
% \end{aligned}
% \right.
% ```
% with the output
% ```math
% P_\mathrm{mech} = P_\mathrm{rate}\left(\frac{T_2}{T_3}P_\mathrm{v} + \Bigl(1 - \frac{T_2}{T_3}\Bigr)P_\mathrm{rh} - D_t\,\omega\right)
% ```
%
% `Pv` is frozen while it is at `VMAX` or `VMIN` and pushed further out (non-windup
% limits on the valve, as in the model libraries). The output is the lead-lag
% `(1+T2*s)/(1+T3*s)` of `Pv`, written with the state `Prh`.
%
% Base: the model libraries give `R`, `VMAX`, `VMIN` and `Dt` in pu of the machine base
% (MBASE in PSS/E, the turbine rating Trate in PowerWorld) and the speed deviation in pu.
% Here they are in pu of the rated MW, and `Prate` is the rated MW of the machine divided
% by the system base, as for the other governors: `Pmech = Prate*Pt` for the turbine output
% `Pt` [pu of the rated MW]. The default `Prate` NaN uses the operation `Pmax` of the
% generator, which stands in for the rated MW (1 if not finite and positive; see
% controller.governor.abstract). In the steady state `dPmech = -Prate/R*domega` (with
% `Dt = 0`). With `VMAX = 1` the turbine output can rise up to `Prate`, so set `Prate` to
% the maximum continuous output of the unit.
%
% Defaults: `R = 0.05` (5 % droop), `T1 = 0.5` s, `T2 = 3` s and `T3 = 10` s (the
% high-pressure fraction `T2/T3 = 0.3` and a reheater time constant of 10 s),
% `VMAX = 1`, `VMIN = 0` and `Dt = 0`.
%
% <@Citations>
% - IEEE PES Power System Dynamic Performance Committee, Task Force on Turbine-Governor
%   Modeling, "Dynamic models for turbine-governors in power system studies," IEEE PES
%   Tech. Rep. PES-TR1, Jan. 2013, sec. 2.2, fig. 2-1,
%   [https://site.ieee.org/fw-pes/files/2013/01/PES_TR1.pdf](https://site.ieee.org/fw-pes/files/2013/01/PES_TR1.pdf).
% - PowerWorld Corporation, "Governor model: TGOV1 and TGOV1D," PowerWorld Simulator Help,
%   [https://www.powerworld.com/WebHelp/Content/TransientModels_HTML/Governor%20TGOV1%20and%20TGOV1D.htm](https://www.powerworld.com/WebHelp/Content/TransientModels_HTML/Governor%20TGOV1%20and%20TGOV1D.htm)
%   (accessed 2026-12-12).
% - NERC, "Reliability guideline: Application guide for modeling turbine-governor and
%   active power-frequency controls in interconnection-wide stability studies," Jun. 2019,
%   app. B,
%   [https://www.nerc.com/comm/RSTC_Reliability_Guidelines/Reliability_Guideline-Application_Guide_for_Turbine-Governor_Modeling.pdf](https://www.nerc.com/comm/RSTC_Reliability_Guidelines/Reliability_Guideline-Application_Guide_for_Turbine-Governor_Modeling.pdf).
% - P. Kundur, *Power System Stability and Control*. New York, NY, USA: McGraw-Hill, 1994, ch. 9.
%
% <@Examples>
% Attach TGOV1 to a generator rated 250 MW (2.5 pu on the 100 MVA system base) and trip a load:
%
% ```matlab
% net = network.IEEE9bus();
% gen = net.a_Bus{1}.a_Component{1};
% gen.add_local_controller("gov-TGOV1", parameter=struct(Prate=2.5));
% net.initialize;
% sc  = net.add_scenario("trip");
% sc.add_trip(net.a_Bus{5}.a_Component{1}.s_tag, 1);
% sol = net.simulate("trip", Time=[0,30]);
% ```
% Every generator of the IEEE 39-bus system with TGOV1:
%
% ```matlab
% net = network.IEEE39Bus(LocalController=true, Governor=true);
% ```
%
% See also controller.governor.IEEJ_LPT1, controller.governor.abstract, network.IEEE39Bus

    properties (Constant, Hidden) % Model definition
        key = "gov-TGOV1"  % Model key that selects this class in `Component.add_local_controller`.
    end

    methods (Access={?Component})
        function obj = TGOV1(tag, param)
        % Create a TGOV1 governor with the tag "CG" + tag.
            arguments (Input)
                tag         (1,1) string                             % Tag suffix; the controller tag is "CG" + tag.
                param.Prate (1,1) double {mustBePositiveOrNaN} = NaN % [pu] Rated MW of the machine divided by the system base; NaN: the operation Pmax of the generator, which stands in for the rated MW (1 if not finite).
                param.R     (1,1) double {mustBePositive} = 0.05     % [pu] Permanent droop on the rated MW.
                param.T1    (1,1) double {mustBePositive} = 0.5      % [s] Time constant of the valve (steam bowl).
                param.T2    (1,1) double {mustBeNonnegative} = 3     % [s] Lead time constant of the turbine (T2/T3: fraction of the high-pressure stage).
                param.T3    (1,1) double {mustBePositive} = 10       % [s] Lag time constant of the turbine (reheater).
                param.VMAX  (1,1) double = 1                         % [pu] Upper limit of the valve position (of the rated MW).
                param.VMIN  (1,1) double = 0                         % [pu] Lower limit of the valve position (of the rated MW).
                param.Dt    (1,1) double = 0                         % [pu] Turbine damping coefficient (on the rated MW).
            end
            arguments (Output)
                obj  % TGOV1 object.
            end
            obj@controller.governor.abstract(tag)

            obj.a_Parameter{cellfun(@(p) p.s_tag=="dynamics", obj.a_Parameter)} = Parameter(obj, "dynamics", struct( ...
                "Prate", param.Prate, ...
                    "R", param.R, ...
                   "T1", param.T1, ...
                   "T2", param.T2, ...
                   "T3", param.T3, ...
                 "VMAX", param.VMAX, ...
                 "VMIN", param.VMIN, ...
                   "Dt", param.Dt));

            obj.sv_x    = ["Pv"; "Prh"];
            obj.sv_u    = ["omega"; "Pref"];
            obj.sv_para = ["Prate"; "R"; "T1"; "T2"; "T3"; "VMAX"; "VMIN"; "Dt"];
        end
    end

    methods (Static)
        Mass = fcn_Mass(t, x, V, u, param, omega0)
        dx = fcn_dx(t, x, V, u, param, omega0)
        y = fcn_y(t, x, V, u, param, omega0)
        [Axx,Bxv,Bxu] = Jacobi_dx(t, x, V, u, param, omega0)
        [Cyx,Dyv,Dyu] = Jacobi_Y(t, x, V, u, param, omega0)
    end
end
