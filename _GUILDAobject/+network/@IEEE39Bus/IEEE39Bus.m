
classdef IEEE39Bus < PowerNetwork
% IEEE 39-bus test system (New England 10-machine), with AVRs, PSSs and governors on request.
% The 39-bus, 10-machine New England system.
% It has 39 buses, 46 branches (34 lines and 12 transformers), 10 generators and
% 19 loads; 60 Hz.
%
% Bus types:
%
% - Slack bus: bus 31
% - PV buses: bus 30 and buses 32 to 39
% - PQ buses: buses 1 to 29
%
% Data:
%
% - Lines are pi lines with the line charging given at each end (`C = b/2`);
%   transformers are two_winding_transformer branches with `C = 0` and their tap.
% - Generators are gen-2axis models; `M = 2H` with `H` on the system base (the
%   frequency deviation `omega` of gen-2axis is in pu) and `D = 2`.
% - Loads are load-power models. The buses without a generator or a load have a
%   load-power model with `P = Q = 0`.
% - By default (`LocalController=false`, `Governor=false`) each generator keeps the Static
%   AVR and governor (`avr-static`, `gov-static`), which hold `Vfield` and `Pmech` at their
%   equilibrium. With `LocalController=true` each generator has the AVR of Table 3 and the
%   PSS of Table 4 of the report of Hiskens (`local_controller/avr-ST1`,
%   `local_controller/pss-PSS1`); the governor stays `gov-static` (constant `Pmech`, as
%   in the report) unless `Governor=true`:
%   - The AVR (`TR`, `KA`, `TA`, `TB`, `TC`, `EfdMax`, `EfdMin`) is
%     controller.avr.AVR_ST1 with `ttr = TR = 0.01`, `kap = KA = 200`, `tap = TA = 0.015`
%     and the limiter on (`Limiter = 1`, `Vap_max = 5`, `Vap_min = -5`). AVR_ST1 has no
%     lead-lag `(1+TC*s)/(1+TB*s)` (`TC = 1`, `TB = 10`); the rate feedback
%     `tst = TC = 1`, `kst = (TB-TC)/KA = 0.045` gives the transfer function
%     `KA*(1+TC*s)/(1+(TB+TA)*s+TA*TC*s^2)`, which differs from the report's
%     `KA*(1+TC*s)/((1+TB*s)*(1+TA*s))` in the `s^2` term only.
%   - The PSS (`K`, `TW`, `T1` to `T4`, `VPSSmax`, `VPSSmin`) is controller.pss.PSS1 with
%     `kpss = K*120*pi` (the report feeds the speed in rad/s, gen-2axis in pu),
%     `tWS = TW`, `tn1 = T1`, `td1 = T2`, `tn2 = T3`, `td2 = T4` and the output within
%     `+-0.2`.
%   - The generator and load data are not changed (constant-power loads, `D = 2`).
% - The report has no governor data. With `Governor=true` each generator gets the
%   steam turbine-governor TGOV1 (`gov-TGOV1`, controller.governor.TGOV1), the simplest
%   standard model of the model libraries, with its default values: `R = 0.05`,
%   `T1 = 0.5`, `T2 = 3`, `T3 = 10`, `VMAX = 1`, `VMIN = 0`, `Dt = 0`. The report gives no
%   ratings either, so each unit is rated at `Prate = P/0.8` (`P`: its output in the
%   data, 80 % loading); the valve can then raise the output by 25 % of `P`. This is
%   independent of `LocalController`: both true give the AVR, the PSS and the governor.
%   In the steady state after a load change `dP` the frequency deviation is about
%   `-dP*R/sum(Prate)` (`sum(Prate)` = 76.8 pu).
% - The diagram layout (net.plot_diagram) follows Figure 1 of I. Hiskens, "IEEE PES
%   Task Force on Benchmark Systems for Stability Controls: Report on the 39-bus
%   system (New England Reduced Model)", 2013. The loads with `P = Q = 0`, which the
%   figure does not show, are short stubs at free places of their buses.
%
% With the Static AVRs and governors only (`LocalController=false`, the default) the
% equilibrium is small-signal unstable: one real eigenvalue is about +0.29 1/s. It is
% a mode of the voltages `Eq'` (the field voltages are fixed, and the constant-power
% loads draw more current when the voltages fall, so a voltage drop is not restored).
% With the AVRs and PSSs (`LocalController=true`) it is stable with the same
% constant-power loads: the largest real part apart from the zero mode of the common
% angle is about -0.013 1/s, and the least damped oscillation (0.64 Hz) has the damping
% ratio 0.080. With the governors as well (`LocalController=true, Governor=true`) it is
% stable too: the largest real part apart from the zero mode is about -0.10 1/s (the
% reheaters, `1/T3`) and the smallest damping ratio 0.092. The governors alone
% (`Governor=true`) do not remove the unstable mode of `Eq'`.
%
% A constant-power load cannot be supplied at the low voltages of a bus fault, so
% `net.simulate` with `add_fault` stops at the start of the fault (no consistent
% initial condition, GUILDA:SolverODE:InitialConditionFailed), with or without the
% local controllers. For a fault, replace the loads with load-impedance first (third
% example).
%
% <@Citations>
% - I. Hiskens, "IEEE PES Task Force on Benchmark Systems for Stability Controls: Report
%   on the 39-bus system (New England Reduced Model)," Tech. Rep., 2013,
%   [https://cmte.ieee.org/pes-psdp/?p=331](https://cmte.ieee.org/pes-psdp/?p=331).
% - T. Athay, R. Podmore, and S. Virmani, "A practical method for the direct analysis of
%   transient stability," *IEEE Trans. Power App. Syst.*, vol. PAS-98, no. 2, pp. 573–584,
%   1979, doi: [10.1109/TPAS.1979.319407](https://doi.org/10.1109/TPAS.1979.319407).
% - M. A. Pai, *Energy Function Analysis for Power System Stability*. Boston, MA, USA:
%   Kluwer Academic, 1989, doi:
%   [10.1007/978-1-4613-1635-0](https://doi.org/10.1007/978-1-4613-1635-0).
%
% <@Examples>
% ```matlab
% net = network.IEEE39Bus();
% res = net.calculate_powerflow();
% ```
% With the AVRs and PSSs of the report, the equilibrium is stable:
%
% ```matlab
% net = network.IEEE39Bus(LocalController=true);
% res = net.get_sys();
% sct = res.get_mode();
% sct.tab_mode(1:3, :)                 % the least stable modes first
% ```
% ```matlab
% net = network.IEEE39Bus(LocalController=true);
% for b = 1:numel(net.a_Bus)
%     c = net.a_Bus{b}.a_Component;
%     for k = 1:numel(c)
%         if isa(c{k}, "component.load.power") && any(c{k}.tab_parameter.powerflow{1, ["P","Q"]} ~= 0)
%             net.a_Bus{b}.replace_component(c{k}.s_tag, "load-impedance");
%         end
%     end
% end
% net.initialize();
% sc = net.add_scenario("fault");
% sc.add_fault("B016", [1, 1.05]);
% res = net.simulate("fault");
% ```
% With the governors as well; each is rated at its output in the data over 0.8:
%
% ```matlab
% net = network.IEEE39Bus(LocalController=true, Governor=true);
% net.get_element("B030SG1").governor.tab_parameter.dynamics   % Prate = 2.5/0.8
% ```
%
% See also controller.avr.AVR_ST1, controller.pss.PSS1, controller.governor.TGOV1, network.IEEE68bus, network.IEEE9bus

    methods
        function obj = IEEE39Bus(opt)
            % Create the network from the CSV data in the class folder.
            arguments (Input)
                opt.LocalController (1,1) logical = false  % true to add the AVR and the PSS of the report to every generator; false keeps the default Static AVR and governor (avr-static, gov-static) on the generators.
                opt.Governor        (1,1) logical = false  % true to add the steam turbine-governor TGOV1 (gov-TGOV1, default values, Prate = P/0.8) to every generator; false keeps the Static governor (gov-static). The report has no governors.
            end
            arguments (Output)
                obj  % IEEE39Bus network.
            end
            s_filepath   = mfilename("fullpath");
            s_dirpath    = fileparts(s_filepath);
            PowerNetwork.import(s_dirpath, Network=obj, Initialize=false);   % with the controllers of local_controller/
            if ~opt.LocalController
                % no controller of local_controller/: the generators keep the default Static AVR and governor
                for b = 1:numel(obj.a_Bus)
                    for comp = reshape(obj.a_Bus{b}.a_Component, 1, [])
                        for con = reshape(comp{1}.a_LocalController, 1, [])
                            if con{1}.key ~= "avr-static" && con{1}.key ~= "gov-static"
                                s_role = con{1}.s_role;
                                comp{1}.remove_local_controller(con{1}.s_tag, RemoveNested=true);   % the PSS under an AVR too
                                if s_role == "avr"
                                    comp{1}.add_local_controller("avr-static");
                                elseif s_role == "governor"
                                    comp{1}.add_local_controller("gov-static");
                                end
                            end
                        end
                    end
                end
            end
            if opt.Governor
                % TGOV1 with its defaults on every generator, rated at P/0.8 (80 % loading)
                for b = 1:numel(obj.a_Bus)
                    for comp = reshape(obj.a_Bus{b}.a_Component, 1, [])
                        if isa(comp{1}, "component.generator.abstract")
                            r_P = comp{1}.tab_parameter.powerflow{1, 'P'};
                            comp{1}.add_local_controller("gov-TGOV1", parameter=struct(Prate=r_P/0.8));
                        end
                    end
                end
            end
            obj.initialize;
        end
    end
end
