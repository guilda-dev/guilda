classdef IEEJ_WEST10 < PowerNetwork
% IEEJ WEST 10-machine standard model, with rotating-exciter AVRs and governors on request.
% The WEST 10-machine model of the standard power system models of the Institute of
% Electrical Engineers of Japan: a longitudinal 60 Hz, 500 kV system that shows the
% long-period oscillations of the Japanese 60 Hz grid. It has 27 buses, 42 branches
% (32 lines and 10 transformers), 10 generators and 17 loads; 60 Hz, 1000 MVA base.
% `Section` selects the peak (daytime) or the night power-flow section; the generator
% ratings and the transformer reactances differ between them.
%
% Source: IEEJ report on the standard models, section 4.3 and appendices 1 and 2,
% http://www2.iee.or.jp/~pes/model/kikan/kikan_mokuji.html, and its input data in the
% format of the Y-method program of CRIEPI.
%
% Bus types (the bus tags `B001` to `B030` are the node numbers of the report; 10, 11
% and 20 do not exist):
%
% - Slack bus: `B030` (generator G10)
% - PV buses: `B021` to `B029` (generators, 1.03 pu), and `B001`, `B009`, `B012` to
%   `B019` (loads, 1.00 pu)
% - PQ buses: `B002` to `B008`
%
% Data:
%
% - Lines are pi branches with the per-circuit `R`, `X` of the input data and `C = YC`
%   (the input data give the charging at each end, `YC = Y/2`). A card with two circuits
%   is two branches, named with `_1` and `_2` (e.g. `LINE20_1`, `LINE20_2`), so that one
%   circuit can be opened (Scenario.add_open_branch). The bus voltages and angles are the
%   same as with one branch of `R/2`, `X/2`, `2*C` per card (within 1e-14).
% - Transformers are pi_transformer branches with the input `X` (0.14 pu on the machine
%   rating), `R = 0`, `C = 0`, `tap = 1`, `phase = 0`.
% - Every branch has `circuit = 1` (column `circuit` of `branch/parameter.csv`): a line
%   branch is one circuit, and a transformer is taken as one bank (the data give no bank
%   count).
% - Generators have `P = PG`, `Q = NaN`, and the rating `baseMVA = GMVA` of the section.
%   Reactances and `M` (7 s) are converted from the machine rating to the system base:
%   `X*1000/GMVA`, `M*GMVA/1000`.
% - The buses with a set voltage and no generation hold it with the load (`Q = NaN`). The
%   report treats the reactive support in the same way, as the power factor of the load.
% - The report gives no bus limits or OPF data; these are the GUILDA defaults (`Vmin`
%   0.5, `Vmax` 1.5, OPF cost `HP = fP = 1` for generators and 0 for loads). `baseKV` is
%   500; the report gives no voltage for the generator buses, and the value is not used
%   in any calculation.
%
% Generators (Y-method `LGT = 4`, standard constants `NGT = 2`, appendix table 1.1):
%
% - They are gen-park models. `LGT = 4` has a field circuit and one damper on each axis,
%   and the standard constants have no q-axis transient values. The q-axis transient
%   circuit of gen-park is removed with `Xq_p = Xq`, which keeps `Ed` at 0; `Tq_p = 1` is
%   not a report value and has no effect then. The q-axis damper is `Xq_pp` with `Tq_pp`.
% - The source gives short-circuit time constants; gen-park uses open-circuit ones:
%   `Td_p = Td'*Xd/Xd'` and `Td_pp = Td''*Xd'/Xd''` (the usual approximations), and
%   `Tq_pp = Tq''*Xq/Xq''`, which is exact for the single q-axis circuit left with
%   `Xq_p = Xq` (`Xq'/Xq''` is the same factor).
% - `D = 0`: the `DG` field of the input data is blank.
% - The armature time constant `Ta` (0.40 s) is not used: GUILDA has no stator transients.
%   The input data have no saturation.
%
% Local controllers (`LocalController=true`; with false, the default, every generator keeps
% the Static AVR and governor, `avr-static` and `gov-static`):
%
% - AVRs (Y-method `LAT = 1`, appendix figure 1.1 (a), `local_controller/avr-DC1`): the block
%   diagram is controller.avr.AVR_DC1 with `ttr = 0`, `kap = 1`, `tap = 0.2` and the limit
%   `Vap_max = 100`, `Vap_min = -100` on the first lag, then `tex = 0.02`, `aex1 = 0.01`,
%   `aex2 = bex = 0`, which is the source's `100/(1 + 2s)`, the field voltage limit
%   `Vfld_max = 4`, `Vfld_min = 0`, and `kst = 0.1`, `tst = 0.5`. `Vref` takes the place of
%   the field setting `EFS`. The equilibrium field voltages are 2.10 (peak) and 1.64 to
%   1.97 (night). `Limiter = 1` applies both limits; set it to false to ignore them.
% - Governors (`local_controller/gov-LPT1`): every generator has `LPT = 1`
%   with the standard constants (appendix figure 1.2 (a)), which is
%   controller.governor.IEEJ_LPT1 with its default constants, `Prate` = the rated output
%   of the input data (0.9 of `GMVA`) / 1000 MVA, and `PLM` = 5 % at peak and 3 % at
%   night. At peak the machines run at their rated output except G10 (servo position
%   0.9975), so the margin of 5 % reaches the servo limit 1.05.
%
% Differences from the report:
%
% - Loads are load-ZIP models with the default parameters, which are the voltage
%   characteristic of the report's load (`NLT = 2`): constant-current `P`, changing to
%   constant impedance below 0.7 pu, and constant-impedance `Q`. The frequency
%   characteristic of `NLT = 2`, 3.33 %/Hz for `P`, is not represented: the load power
%   does not depend on the frequency.
%
% Comparison with the report:
%
% - The power flow matches the flow diagrams of figure 4.10 within one unit of the last
%   printed digit (bus voltages and angles, generator outputs, slack power, load
%   reactive power and line flows), except two values that look like misprints of the
%   figure: at peak the flow from bus 2 to 3 is printed 1.428 (GUILDA 1.4824), and at
%   night G7 is printed 3.600+j1.472 while the Y-method data give PG = 3.00 (GUILDA
%   3.000+j1.427).
% - Without governors the equilibrium is stable with the AVRs (largest real part -0.14 at
%   peak and -0.091 at night, apart from the zero modes of the common angle and
%   frequency) and unstable without them (`LocalController=false`, the default: the Static AVRs and
%   governors only) at peak (real part 0.069); the night one is then stable (largest real
%   part -0.025). With the governors
%   the least damped modes are of 1.5 s at peak, which is slightly unstable (real part
%   +0.0011), and of 2.1 s at night, with almost no damping (real part -0.0009). The
%   slowest swing modes are of 2.5 s (peak) and 2.1 s (night) with governors, and 2.9 s
%   and 2.3 s without. The report gives periods of about 3 s (peak) and 2.5 s (night).
% - The report states that its case C at peak (table 4.5) is stable with `NLT = 2` and not
%   with constant-impedance loads; here it is out of step with the load-ZIP loads too.
%
% Simulation: runs without an event stay at the equilibrium (both sections, with and
% without governors, over 60 s), and a fault at `B003` at peak completes with the default
% settings and with `Tolerance` 1e-6 and `AbsoluteTolerance` 1e-8. Out-of-step runs can
% stop the solver (flag -1) once the angles are large.
%
% Source of the data:
%
% The standard power system models were made by 電気学会 電力系統モデル標準化調査専門委員会
% (the IEEJ technical committee on the standardization of power system models) and are
% detailed in 電気学会技術報告 第754号「電力系統の標準モデル」. The original data,
% 「電力系統の標準モデルデータ」, can be downloaded from the IEEJ web page
% [https://www.iee.jp/pes/ele_systems/base_model/](https://www.iee.jp/pes/ele_systems/base_model/).
% IEEJ may revise the models from time to time. GUILDA has converted the data to its own
% format. GUILDA obtained the data, ModelData (revision 2000-09-21), on 2026-12-11; they
% agree with the GUILDA input data of the four IEEJ networks (EAST10, WEST10, EAST30 and
% WEST30).
%
% Options:
%
% - `Generator`: the model of every generator, `"gen-park"` (default, the data),
%   `"gen-2axis"`, `"gen-1axis"` or `"gen-classical"`. A simpler model takes the
%   parameters of the data that it has and drops the others: gen-2axis `M`, `D`, `Xd`,
%   `Xd_p`, `Xq`, `Xq_p`, `Td_p`, `Tq_p`; gen-1axis `M`, `D`, `Xd`, `Xq`, `Xd_p`, `Td_p`;
%   gen-classical `M`, `D` and `Xd = Xq = Xd_p` of the data (a constant voltage behind the
%   transient reactance). The power flow does not depend on the generator model.
% - `LocalController`: `true` gives every role not set by the options below the
%   controllers of `local_controller/` (the AVR avr-DC1 of every generator and the
%   governors of the source); `false` (default) leaves the Static AVR and governor only.
% - `AVR`: `"avr-static"` or `"avr-DC1"`; `PSS`: `"none"` only, since the source has no
%   PSS. `Governor`: a string vector of `"gov-static"`,
%   `"gov-LPT1"`: a machine gets the governor that the source gives it when that key is in
%   the vector, and the Static governor otherwise. Every machine has LPT1 in the source.
%   `Governor="gov-static"` gives every machine the Static governor. Each overrides
%   `LocalController` for its role.
% - With `Generator="gen-classical"`, which has no field dynamics, an AVR other than
%   `"avr-static"` is an error, also when `LocalController=true` asks for it; governors
%   are allowed.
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
% - 電気学会 電力系統モデル標準化調査専門委員会, 「電力系統の標準モデル」,
%   電気学会技術報告 第754号, 1999.
% - 電気学会 電力・エネルギー部門, 「電力系統の標準モデル」,
%   [https://www.iee.jp/pes/ele_systems/base_model](https://www.iee.jp/pes/ele_systems/base_model)
%   (accessed 2026-11-25).
%
% <@Examples>
% Run the power flow of the night section and simulate case E of table 4.5 (with the AVRs
% and governors): a fault at
% bus 4 for 70 ms, then one circuit of line 50 opened for good:
%
% ```matlab
% net   = network.IEEJ_WEST10(Section="night", LocalController=true);
% res   = net.calculate_powerflow();
% sc    = net.add_scenario("fault-open", Time=[0,20]);
% sc.add_fault("B004", [0.1,0.17]);
% sc.add_open_branch("LINE50_1", 0.17);
% sol   = net.simulate("fault-open");
% ```
%
% See also controller.avr.AVR_DC1, controller.governor.IEEJ_LPT1, component.generator.park, Scenario

    properties(Constant) % Data
        ver = 2  % Version of the bundled network data.
    end

    methods
        function obj = IEEJ_WEST10(opt)
            % Create the network from the CSV data of one power-flow section.
            arguments (Input)
                opt.Section         (1,1) string {mustBeMember(opt.Section, ["peak","night"])} = "peak"  % Power-flow section: "peak" or "night".
                opt.Generator       (1,1) string {mustBeMember(opt.Generator, ["gen-park","gen-2axis","gen-1axis","gen-classical"])} = "gen-park"  % Model of every generator: the model of the data or a simpler one (see the class help).
                opt.LocalController (1,1) logical = false  % true: the controllers of local_controller/ (an AVR on every generator and the governors) for every role not given; false: the Static AVR and governor only.
                opt.AVR             (1,:) string {mustBeMember(opt.AVR, ["avr-static","avr-DC1"])}  % AVR models to keep from the data; the other generators get "avr-static" (default: from LocalController).
                opt.PSS             (1,:) string {mustBeMember(opt.PSS, "none")}  % PSS models to keep from the data: the data has no PSS, so "none" only (default: from LocalController).
                opt.Governor        (1,:) string {mustBeMember(opt.Governor, ["gov-static","gov-LPT1"])}  % Governor models to keep from the data; the other generators get "gov-static" (default: from LocalController).
                opt.Lossless        (1,1) string {mustBeMember(opt.Lossless, ["none","ignoreR","ignoreG","rotate"])} = "none"  % Branches as pure reactances: "none" (the data), "ignoreR", "ignoreG" or "rotate" (see the class help).
            end
            arguments (Output)
                obj  % IEEJ_WEST10 network.
            end
            s_dirpath = fullfile(fileparts(mfilename("fullpath")), opt.Section);
            PowerNetwork.import(s_dirpath, Network=obj, Initialize=false);   % with the controllers of local_controller/
            c_opt = namedargs2cell(rmfield(opt, ["Section","Lossless"]));
            tools.set_generator_models(obj, c_opt{:});
            tools.set_lossless(obj, opt.Lossless);
            obj.initialize;
        end
    end
end
