
classdef IEEE39Bus < PowerNetwork
% IEEE 39-bus test system (New England 10-machine), with AVRs and PSSs on request.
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
% - By default (`LocalController=false`) each generator keeps the Static AVR and governor
%   (`avr-static`, `gov-static`), which hold `Vfield` and `Pmech` at their equilibrium.
%   With `LocalController=true` each generator has the AVR of Table 3 and the PSS of
%   Table 4 of the report of Hiskens (`local_controller/avr-ST1`,
%   `local_controller/pss-PSS1`); the governor stays `gov-static` (constant `Pmech`, as
%   in the report):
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
% ratio 0.080.
%
% A constant-power load cannot be supplied at the low voltages of a bus fault, so
% `net.simulate` with `add_fault` stops at the start of the fault (no consistent
% initial condition, GUILDA:SolverODE:InitialConditionFailed), with or without the
% local controllers. For a fault, replace the loads with load-impedance first (third
% example).
%
% Options:
%
% - `Generator`: the model of every generator, `"gen-2axis"` (default, the data),
%   `"gen-1axis"` or `"gen-classical"`. A simpler model takes the parameters of the data
%   that it has and drops the others: gen-1axis `M`, `D`, `Xd`, `Xq`, `Xd_p`, `Td_p` (no
%   `Xq_p`, `Tq_p`); gen-classical `M`, `D` and `Xd = Xq = Xd_p` of the data (a constant
%   voltage behind the transient reactance). The power flow does not depend on the
%   generator model.
% - `LocalController`: `true` gives every role not set by the options below the
%   controllers of `local_controller/` (the AVR avr-ST1 and the PSS pss-PSS1 of every
%   generator); `false` (default) leaves the Static AVR and governor only.
% - `AVR`: `"avr-static"` or `"avr-ST1"`; `PSS`: `"none"` (no PSS) or `"pss-PSS1"`;
%   `Governor`: `"gov-static"` only, since the data has no governor (every generator
%   keeps the Static governor). Each overrides `LocalController` for its role, e.g.
%   `LocalController=true, PSS="none"` gives the AVRs without PSSs. With
%   `AVR="avr-static"` a PSS acts on the field voltage through the Static AVR
%   (controller.avr.Static).
% - With `Generator="gen-classical"`, which has no field dynamics, an AVR other than
%   `"avr-static"` or a PSS is an error, also when `LocalController=true` asks for them.
% - `Lossless`: makes the network lossless. The series impedance `z = R + jX` of every
%   branch (pi lines and two_winding_transformer transformers) becomes a pure reactance
%   `jX'`: `"none"` (default) keeps the data, `"ignoreR"` sets `R = 0` (`y = 1/(jX)`),
%   `"ignoreG"` keeps the susceptance of `1/z` (`y = j*imag(1/z)`, `X' = (R^2 + X^2)/X`)
%   and `"rotate"` turns `1/z` onto the susceptance axis with its magnitude
%   (`y = -j*abs(1/z)`, `X' = sqrt(R^2 + X^2)`). The line charging `C`, the taps and the
%   phases stay, `Gshunt` of every bus is set to 0 and the loads do not change, so the
%   generators supply exactly the loads (tools.set_lossless).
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
%
% See also controller.avr.AVR_ST1, controller.pss.PSS1, network.IEEE68bus, network.IEEE9bus

    methods
        function obj = IEEE39Bus(opt)
            % Create the network from the CSV data in the class folder.
            arguments (Input)
                opt.Generator       (1,1) string {mustBeMember(opt.Generator, ["gen-2axis","gen-1axis","gen-classical"])} = "gen-2axis"  % Model of every generator: the model of the data or a simpler one (see the class help).
                opt.LocalController (1,1) logical = false  % true: the controllers of local_controller/ (the AVR and the PSS of the report on every generator) for every role not given; false: the Static AVR and governor only.
                opt.AVR             (1,:) string {mustBeMember(opt.AVR, ["avr-static","avr-ST1"])}  % AVR models to keep from the data; the other generators get "avr-static" (default: from LocalController).
                opt.PSS             (1,:) string {mustBeMember(opt.PSS, ["none","pss-PSS1"])}  % PSS models to keep from the data, "none" for no PSS (default: from LocalController).
                opt.Governor        (1,:) string {mustBeMember(opt.Governor, "gov-static")}  % Governor models to keep from the data: the data has no governor, so "gov-static" only (default: from LocalController).
                opt.Lossless        (1,1) string {mustBeMember(opt.Lossless, ["none","ignoreR","ignoreG","rotate"])} = "none"  % Branches as pure reactances: "none" (the data), "ignoreR", "ignoreG" or "rotate" (see the class help).
            end
            arguments (Output)
                obj  % IEEE39Bus network.
            end
            s_dirpath = fileparts(mfilename("fullpath"));
            PowerNetwork.import(s_dirpath, Network=obj, Initialize=false);   % with the controllers of local_controller/
            c_opt = namedargs2cell(rmfield(opt, "Lossless"));
            tools.set_generator_models(obj, c_opt{:});
            tools.set_lossless(obj, opt.Lossless);
            obj.initialize;
        end
    end
end
