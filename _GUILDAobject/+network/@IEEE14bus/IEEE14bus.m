classdef IEEE14bus < PowerNetwork
% IEEE 14-bus test system (MATPOWER case14).
% The IEEE 14-bus system represents a part of the American Electric Power
% System and is a standard test case for power flow, stability and
% contingency analysis. It has 14 buses, 20 branches (16 lines and 4
% transformers in case14), 5 generators and 12 loads on a 100 MVA base.
%
% Bus types:
%
% - Slack bus: bus 1
% - PV buses: buses 2, 3, 6 and 8
% - PQ buses: the other buses
%
% Data:
%
% The power-flow and OPF data are those of MATPOWER case14: line constants
% (`C = b/2` at each end), transformer taps, loads, the bus shunt, bus voltage
% limits 0.94-1.06, generator limits and the gencost (`HP = c2*100^2`,
% `fP = c1*100`). GUILDA-specific choices:
%
% - Every generator (the compensators at buses 3, 6 and 8 too) is a gen-park
%   model with the same dynamic parameters; case14 has no dynamic data.
% - Bus 7 has a load with zero power, so a load can be changed there.
% - Loads have no OPF cost (`HP = fP = 0`); a fixed load's cost would only add a constant.
% - Branch 7-9 (a transformer winding in case14, tap 1) is a pi line.
%
% Diagram:
%
% ```
%                           LL             LL
%                           |              |
%                 (13) ===========       ===== (14)
%                       |   |   |         | |
%             LL        |   |   └---------┘ └------------┐
%             |         |   |                            |
%      (12) =====       |   |        LL      LL          |
%            | |        |   |        |       |           |
%            | └--------┘   | (11) =====   ===== (10)    |
%            |              |       | |     | |          |
%            └----------┐   |   ┌---┘ └-----┘ └-----┐    |
%                       |   |   |                   |    |   ┌-- LL
%                       |   |   |                   |    |   |
%                      =========== (6)       (9) ==============
%                       |   |   |                 |   |      | ┌-----------┐
%                       SC  |   LL               ///  |      | |           |
%                          ~~~                       ~~~    ~~~~~ (7)     === (8)
%                           |                         |       |            |
%   SG               LL --┐ |                         |       |            SC
%   |                     | |                     ============== (4)
% ===== (1)              ======= (5)               |  |  |    |
%  | |                    | | |                    |  |  |    LL
%  | └--------------------┘ | └--------------------┘  |  |
%  └----------┐  ┌----------┘                         |  |
%             |  |  ┌---------------------------------┘  |
%             |  |  |                                    |
%             |  |  |                       ┌------------┘
%            ========= (2)                  |
%             |  |  |                       |
%             SG LL |                       |
%                   └-------------------┐   |
%                                       |   |
%                                       |   |
%                                      ======= (3)
%                                       |   |
%                                       SC  LL
%
%
% < symbol >       < name >
%   --, | :   Transmission Line
%    ~~~  :   Transformer
%    SG   :   Synchronous Generator
%    SC   :   Synchronous Compensator
%    LL   :   Load
%    ===  :   Bus
%    (.)  :   Bus Number
%    ///  :   Shunt (bus)
% ```
%
% Options:
%
% - `Generator`: the model of every generator, `"gen-park"` (default, the data),
%   `"gen-2axis"`, `"gen-1axis"` or `"gen-classical"`. A simpler model takes the
%   parameters of the data that it has and drops the others: gen-2axis `M`, `D`, `Xd`,
%   `Xd_p`, `Xq`, `Xq_p`, `Td_p`, `Tq_p`; gen-1axis `M`, `D`, `Xd`, `Xq`, `Xd_p`, `Td_p`;
%   gen-classical `M`, `D` and `Xd = Xq = Xd_p` of the data (a constant voltage behind the
%   transient reactance). The power flow does not depend on the generator model.
% - `LocalController`, `AVR`, `PSS`, `Governor`: the data has no AVR, PSS or governor,
%   so every generator keeps the Static AVR and governor. Each role takes only its
%   static value, `AVR="avr-static"`, `PSS="none"` or `Governor="gov-static"`, and
%   `LocalController=true` gives the same network as the default `false`.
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
% - R. D. Zimmerman, C. E. Murillo-Sánchez, and R. J. Thomas, "MATPOWER: Steady-state
%   operations, planning, and analysis tools for power systems research and education,"
%   *IEEE Trans. Power Syst.*, vol. 26, no. 1, pp. 12–19, 2011, doi:
%   [10.1109/TPWRS.2010.2051168](https://doi.org/10.1109/TPWRS.2010.2051168).
% - University of Washington, "Power Systems Test Case Archive: 14 bus power flow test
%   case," [https://labs.ece.uw.edu/pstca/](https://labs.ece.uw.edu/pstca/) (accessed
%   2026-11-25).
%
% <@Examples>
% Run the power flow and simulate a fault at bus 8:
%
% ```matlab
% net = network.IEEE14bus();
% res = net.calculate_powerflow();
% sc  = net.add_scenario("fault");
% sc.add_fault("B008", [1,1.05]);
% sol = net.simulate("fault");
% ```
%
% Without branch resistance and with classical generators:
%
% ```matlab
% net = network.IEEE14bus(Lossless="ignoreR", Generator="gen-classical");
% res = net.calculate_powerflow();     % the generators supply exactly the loads
% ```
%
% See also network.IEEE14bus_NoTap, PowerNetwork.import_matpower

    properties(Constant) % Data
        ver = 1  % Version of the bundled network data.
    end

    methods
        function obj = IEEE14bus(opt)
            % Create the network from the CSV data in the class folder.
            arguments (Input)
                opt.Generator       (1,1) string {mustBeMember(opt.Generator, ["gen-park","gen-2axis","gen-1axis","gen-classical"])} = "gen-park"  % Model of every generator: the model of the data or a simpler one (see the class help).
                opt.LocalController (1,1) logical = false  % true: the controllers of local_controller/ for every role not given; the data has none, so true gives the same network as false.
                opt.AVR             (1,:) string {mustBeMember(opt.AVR, "avr-static")}  % AVR models to keep from the data: the data has no AVR, so "avr-static" only (default: from LocalController).
                opt.PSS             (1,:) string {mustBeMember(opt.PSS, "none")}  % PSS models to keep from the data: the data has no PSS, so "none" only (default: from LocalController).
                opt.Governor        (1,:) string {mustBeMember(opt.Governor, "gov-static")}  % Governor models to keep from the data: the data has no governor, so "gov-static" only (default: from LocalController).
                opt.Lossless        (1,1) string {mustBeMember(opt.Lossless, ["none","ignoreR","ignoreG","rotate"])} = "none"  % Branches as pure reactances: "none" (the data), "ignoreR", "ignoreG" or "rotate" (see the class help).
            end
            arguments (Output)
                obj  % IEEE14bus network.
            end
            s_dirpath = fileparts(mfilename("fullpath"));
            PowerNetwork.import(s_dirpath, Network=obj, Initialize=false);
            c_opt = namedargs2cell(rmfield(opt, "Lossless"));
            tools.set_generator_models(obj, c_opt{:});
            tools.set_lossless(obj, opt.Lossless);
            obj.initialize;
        end
    end
end
