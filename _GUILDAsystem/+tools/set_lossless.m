function set_lossless(net, Method)
% Make the branches and bus shunts of a network lossless (no conductance).
%
% Every branch keeps its line charging `C`, `tap`, `phase` and `circuit`; its series
% impedance `z = R + jX` (tab_parameter.dynamics) becomes the pure reactance `jX'`
% (R = 0), chosen by Method from the admittance `y = 1/z = G + jB`:
%
% - "none": nothing changes.
% - "ignoreR": `X' = X` (R set to 0), `y' = 1/(jX)`.
% - "ignoreG": `y' = jB`, only the susceptance of `y`: `X' = (R^2 + X^2)/X`.
% - "rotate": `y'` has the magnitude of `y` on the susceptance axis, `y' = -j|y|` for an
%   inductive branch: `X' = sign(X)*sqrt(R^2 + X^2)`.
%
% The formulas hold for the series impedance of all circuits together and of each half
% of a T line alike, so the branch types "pi", "T", "pi_transformer" and
% "two_winding_transformer" are converted. Another branch type stops with
% GUILDA:set_lossless:BranchType and a branch with X = 0 with
% GUILDA:set_lossless:ZeroReactance, before anything changes. The shunt conductance
% `Gshunt` of every bus is set to 0 (`Bshunt` stays). Components (loads) do not change.
% Writing the tables makes the power flow of the network stale.
%
% <@Examples>
% ```matlab
% net = network.IEEE14bus();
% tools.set_lossless(net, "ignoreG");
% net.initialize();
% ```
%
% See also network.IEEE14bus, Branch, Bus
    arguments (Input)
        net    (1,1) PowerNetwork  % Network whose branches and buses are changed.
        Method (1,1) string {mustBeMember(Method, ["none","ignoreR","ignoreG","rotate"])}  % Conversion of the series impedance.
    end
    if Method == "none"
        return
    end
    sv_type = ["pi", "T", "pi_transformer", "two_winding_transformer"];
    for k = 1:numel(net.a_Branch)
        br = net.a_Branch{k};
        if ~ismember(br.key, sv_type)
            error(msg("GUILDA:set_lossless:BranchType", char(br.s_tag), char(br.key), char(join(sv_type, ", "))))
        end
        if br.tab_parameter.dynamics.X == 0
            error(msg("GUILDA:set_lossless:ZeroReactance", char(br.s_tag)))
        end
    end
    for k = 1:numel(net.a_Branch)
        br = net.a_Branch{k};
        r_R = br.tab_parameter.dynamics.R;
        r_X = br.tab_parameter.dynamics.X;
        switch Method
            case "ignoreG"
                r_X = (r_R^2 + r_X^2) / r_X;
            case "rotate"
                r_X = sign(r_X) * hypot(r_R, r_X);
        end
        br.tab_parameter.dynamics.X = r_X;
        br.tab_parameter.dynamics.R = 0;
    end
    for k = 1:numel(net.a_Bus)
        net.a_Bus{k}.tab_parameter.dynamics.Gshunt = 0;
    end
end
