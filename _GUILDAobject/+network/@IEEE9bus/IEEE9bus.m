classdef IEEE9bus < PowerNetwork
% IEEE 9-bus test system (WSCC 3-machine), with AVRs and PSSs on request.
% The 9-bus, 3-machine system of the Western System Coordinating Council, as it
% was used in the simulator that preceded GUILDA (network.IEEE9bus_past of
% GUILDA v2). It has 9 buses, 9 branches (6 lines and 3 transformers),
% 3 generators and 3 loads; 60 Hz, 100 MVA base.
%
% Bus types:
%
% - Slack bus: bus 1
% - PV buses: buses 2 and 3
% - PQ buses: the other buses
%
% Data:
%
% The values are those of the v2 CSV files (kept in `archive/IEEE9bus_past`); only
% the format is converted:
%
% - Lines are pi lines and transformers pi_transformer branches (tap 1); the line
%   charging is given at each end (`C = b/2`), as in the v2 files.
% - Generators are gen-1axis models. Their `M`, `D` and reactances are the values of
%   the earlier simulator, not the machine data of the textbook example (Table 7.3).
% - Loads are load-impedance models (constant impedance at the power-flow solution).
% - By default (`LocalController=false`) each generator keeps the Static AVR and governor
%   (`avr-static`, `gov-static`), which hold `Vfield` and `Pmech` at their equilibrium.
%   With `LocalController=true` each generator has an AVR and a PSS
%   (`local_controller/avr-ST1`, `local_controller/pss-PSS1`):
%   - The v2 AVR sadamoto2019 (`Ka`, `Te`) is controller.avr.AVR_ST1 with `kap = Ka`,
%     `tap = Te`, `ttr = 0` (no transducer lag), `kst = tst = 0` and no limits
%     (`Vap_max = Inf`, `Vap_min = -Inf`, `Limiter = 1`).
%   - The v2 PSS (`Kpss`, `Tpss`, `TL1p`, `TL1`, `TL2p`, `TL2`) has the transfer function
%     `Kpss/Tpss * Tpss*s/(1+Tpss*s) * (1+TL1p*s)/(1+TL1*s) * (1+TL2p*s)/(1+TL2*s)`,
%     which is controller.pss.PSS1 with `kpss = Kpss/Tpss`, `tWS = Tpss`, `tn1 = TL1p`,
%     `td1 = TL1`, `tn2 = TL2p`, `td2 = TL2`.
% - The v2 files have no voltage limits, base voltages or OPF data; these are the
%   GUILDA defaults (`Vmin` 0.5, `Vmax` 1.5, `baseKV` 230, OPF cost `HP = fP = 1` for
%   generators and 0 for loads).
%
% Diagram:
%
% ```
%              (2)          (7)        (8)        (9)          (3)
%      SG ---=====--~~~--=======-----=====-----=======--~~~--=====--- SG
%                            |          |          |
%                            |          LL         |
%                            |                     |
%                        LL ===== (5)        (6) ===== LL
%                            |                     |
%                            └-------┐     ┌-------┘
%                                    |     |
%                                   ======== (4)
%                                       |
%                                      ~~~
%                                       |
%                                     ===== (1)
%                                       |
%                                       SG
%
% < symbol >       < name >
%   --, | :   Transmission Line
%    ~~~  :   Transformer
%    SG   :   Synchronous Generator
%    LL   :   Load
%    ===  :   Bus
%    (.)  :   Bus Number
% ```
%
% Options:
%
% - `Generator`: the model of every generator, `"gen-1axis"` (default, the data) or
%   `"gen-classical"`, which takes `M`, `D` and `Xd = Xq = Xd_p` of the data (a constant
%   voltage behind the transient reactance) and drops `Td_p`. The power flow does not
%   depend on the generator model.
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
%   branch (pi lines and pi_transformer transformers) becomes a pure reactance `jX'`:
%   `"none"` (default) keeps the data, `"ignoreR"` sets `R = 0` (`y = 1/(jX)`),
%   `"ignoreG"` keeps the susceptance of `1/z` (`y = j*imag(1/z)`, `X' = (R^2 + X^2)/X`)
%   and `"rotate"` turns `1/z` onto the susceptance axis with its magnitude
%   (`y = -j*abs(1/z)`, `X' = sqrt(R^2 + X^2)`). The line charging `C`, the taps and the
%   phases stay, `Gshunt` of every bus is set to 0 and the loads do not change, so the
%   generators supply exactly the loads (tools.set_lossless).
%
% <@Citations>
% - P. W. Sauer, M. A. Pai, and J. H. Chow, *Power System Dynamics and Stability: With
%   Synchrophasor Measurement and Power System Toolbox*, 2nd ed. Hoboken, NJ, USA:
%   Wiley-IEEE Press, 2017, Example 7.1, Sect. 7.3.4, pp. 142–145, doi:
%   [10.1002/9781119355755](https://doi.org/10.1002/9781119355755).
%
% <@Examples>
% Run the power flow and simulate a fault at bus 7:
%
% ```matlab
% net = network.IEEE9bus();      % Static AVRs and governors only
% res = net.calculate_powerflow();
% sc  = net.add_scenario("fault");
% sc.add_fault("B007", [1,1.05]);
% sol = net.simulate("fault");
%
% % With the AVRs and PSSs
% net = network.IEEE9bus(LocalController=true);
% ```
%
% With the AVRs but without the PSSs:
%
% ```matlab
% net = network.IEEE9bus(LocalController=true, PSS="none");
% ```
%
% See also controller.avr.AVR_ST1, controller.pss.PSS1, network.IEEE68bus

    properties(Constant) % Data
        ver = 1  % Version of the bundled network data.
    end

    methods
        function obj = IEEE9bus(opt)
            % Create the network from the CSV data in the class folder.
            arguments (Input)
                opt.Generator       (1,1) string {mustBeMember(opt.Generator, ["gen-1axis","gen-classical"])} = "gen-1axis"  % Model of every generator: the model of the data or a simpler one (see the class help).
                opt.LocalController (1,1) logical = false  % true: the controllers of local_controller/ (an AVR and a PSS on every generator) for every role not given; false: the Static AVR and governor only.
                opt.AVR             (1,:) string {mustBeMember(opt.AVR, ["avr-static","avr-ST1"])}  % AVR models to keep from the data; the other generators get "avr-static" (default: from LocalController).
                opt.PSS             (1,:) string {mustBeMember(opt.PSS, ["none","pss-PSS1"])}  % PSS models to keep from the data, "none" for no PSS (default: from LocalController).
                opt.Governor        (1,:) string {mustBeMember(opt.Governor, "gov-static")}  % Governor models to keep from the data: the data has no governor, so "gov-static" only (default: from LocalController).
                opt.Lossless        (1,1) string {mustBeMember(opt.Lossless, ["none","ignoreR","ignoreG","rotate"])} = "none"  % Branches as pure reactances: "none" (the data), "ignoreR", "ignoreG" or "rotate" (see the class help).
            end
            arguments (Output)
                obj  % IEEE9bus network.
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
