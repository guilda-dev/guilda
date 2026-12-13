classdef IEEE68bus < PowerNetwork
% IEEE 68-bus test system (NETS-NYPS 16-machine), with AVRs and PSSs on request.
% The 68-bus, 16-machine reduced model of the New England Test System (NETS) and
% the New York Power System (NYPS) with three neighbouring areas, from B. Pal and
% B. Chaudhuri, "Robust Control in Power Systems", Springer, 2005.
% It is a standard benchmark for inter-area oscillations and wide-area control.
% It has 68 buses, 83 branches (64 lines and 19 transformers), 16 generators and
% 35 loads; 60 Hz, 100 MVA base.
%
% Bus types:
%
% - Slack bus: bus 16
% - PV buses: buses 1 to 15
% - PQ buses: buses 17 to 68
%
% Data:
%
% The values are those of the v2 CSV files (kept in `archive/IEEE68bus`) with the
% format converted, except for three generator values corrected to the book:
%
% - Branches with tap 0 in the v2 file are pi lines; the others are pi_transformer
%   branches with the v2 tap and phase. The line charging is given at each end
%   (`C = b/2`), as in the v2 files.
% - Generators are gen-1axis models with the v2 generator_1axis data (`M`, `D`, `Xd`,
%   `Xq`, `Xd_p`, `Td_p`), as network.build used them, except for three values.
%   Table B.1 of the book gives each machine on its own MVA base; on the 100 MVA base
%   with `k = S/100` the reactances are `X/k`, `M = 2*k*H` and the damping `k*D`. The v2
%   data converted three values wrongly, and this network has the values from the book
%   on the 100 MVA base, so they differ from the v2 (archive) data (rows of
%   `component/gen-1axis/dynamics.csv` by `ParameterID`):
%   - `Xd` of G13 (200 MVA, `ParameterID` 13): 0.0148 (v2: 0.0296).
%   - `M` of G14 and G15 (both `ParameterID` 14): 600 (v2: 1200).
%   - `Xd` of G16 (200 MVA, `ParameterID` 15): 0.0178 (v2: 0.0356).
% - Loads are load-impedance models (constant impedance at the power-flow solution).
% - By default (`LocalController=false`) each generator keeps the Static AVR and governor
%   (`avr-static`, `gov-static`), which hold `Vfield` and `Pmech` at their equilibrium.
%   With `LocalController=true` each generator has an AVR and a PSS
%   (`local_controller/avr-ST1`, `local_controller/pss-PSS1`):
%   - The v2 AVR sadamoto2019 (`Ka`, `Te`) is controller.avr.AVR_ST1 with `kap = Ka`,
%     `tap = Te`, `ttr = 0` (no transducer lag) and `kst = tst = 0`.
%   - The AVRs have the limiter on (`Limiter = 1`) with `Vap_max = 5`, `Vap_min = -5`
%     [pu], which the v2 data does not have. +-5 pu is the field voltage limit of the
%     static exciters in the 68-bus data: generator 9 of the PST v3 `data16m.m`
%     (G. Rogers and J. Chow, Power System Toolbox), all 16 machines of the SNL PSTess
%     `data16m.m`, and the SEXS of generator 9 in the PSS/E dyr file of the IEEE PES
%     Task Force benchmark. The equilibrium field voltages (1.03 to 2.43 pu) are inside
%     the limits, so the equilibrium and the linearization do not depend on them.
%   - Setting `Limiter` to false on every AVR removes the limits, as in v2/v3 (see the
%     examples); the results still differ from v2/v3 by the three corrected values.
%   - The v2 PSS (`Kpss`, `Tpss`, `TL1p`, `TL1`, `TL2p`, `TL2`) has the transfer function
%     `Kpss/Tpss * Tpss*s/(1+Tpss*s) * (1+TL1p*s)/(1+TL1*s) * (1+TL2p*s)/(1+TL2*s)`,
%     which is controller.pss.PSS1 with `kpss = Kpss/Tpss`, `tWS = Tpss`, `tn1 = TL1p`,
%     `td1 = TL1`, `tn2 = TL2p`, `td2 = TL2`.
% - The diagram layout (bus `X`, `Y`, `Shape`, `Length`, branch `Path`, `FromOffset`,
%   `ToOffset`, `Style` and component `DX`, `DY`, `Shape`, `Offset`) follows Figure 1 of
%   A. K. Singh and B. C. Pal, "IEEE PES Task Force on Benchmark Systems for Stability
%   Controls: Report on the 68-Bus, 16-Machine, 5-Area System", ver. 3.3, 2013. The figure
%   draws some double circuits as two lines and the branch 63-58 as a line from bus 64;
%   the layout draws each branch of this network once.
% - The v2 files have no voltage limits, base voltages or OPF data; these are the
%   GUILDA defaults (`Vmin` 0.5, `Vmax` 1.5, `baseKV` 230, OPF cost `HP = fP = 1` for
%   generators and 0 for loads).
% - `archive/IEEE68bus` also has data that network.build did not use (generator_park,
%   avr_IEEE_ST1, excitation); they are not part of this network.
%
% With the Static AVRs and governors only (`LocalController=false`, the default) the
% equilibrium is unstable: one real eigenvalue is about +0.10 1/s. With the AVRs and PSSs
% (`LocalController=true`) it is stable; the largest real part apart from the zero mode
% of the common angle is about -0.0052 1/s.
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
% - B. Pal and B. Chaudhuri, *Robust Control in Power Systems*. New York, NY, USA:
%   Springer, 2005, apps. A–B, pp. 171–178, doi:
%   [10.1007/b136490](https://doi.org/10.1007/b136490).
% - A. K. Singh and B. C. Pal, "IEEE PES Task Force on Benchmark Systems for Stability
%   Controls: Report on the 68-bus, 16-machine, 5-area system," ver. 3.3, Tech. Rep.,
%   2013, [https://cmte.ieee.org/pes-psdp/?p=331](https://cmte.ieee.org/pes-psdp/?p=331).
%
% <@Examples>
% Run the power flow and simulate a fault at bus 1, with the AVRs and PSSs:
%
% ```matlab
% net = network.IEEE68bus(LocalController=true);
% res = net.calculate_powerflow();
% sc  = net.add_scenario("fault");
% sc.add_fault("B001", [1,1.05]);
% sol = net.simulate("fault");
% ```
%
% Switch the AVR limiters off, as in v2/v3:
%
% ```matlab
% net = network.IEEE68bus(LocalController=true);
% for i = 1:16
%     avr = net.a_Bus{i}.a_Component{1}.avr;
%     avr.tab_parameter.dynamics.Limiter = false;
% end
% net.initialize();
% ```
%
% See also controller.avr.AVR_ST1, controller.pss.PSS1, network.IEEE9bus

    properties(Constant) % Data
        ver = 1  % Version of the bundled network data.
    end

    methods
        function obj = IEEE68bus(opt)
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
                obj  % IEEE68bus network.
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
