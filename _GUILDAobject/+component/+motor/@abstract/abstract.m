classdef abstract < Component
% Base class of the induction motor models for phasor (RMS) analysis.
%
% An induction motor has the single-cage equivalent circuit: the stator (`Rs`, `Xs`), the
% magnetizing reactance `Xm` and the rotor (`Rr/s`, `Xr`), with the slip
% $s = 1 - \omega_r$ ($\omega_r$ [pu] the rotor speed). The motor drives a mechanical load of
% torque $T_m = T_0 (A\omega_r^2 + B\omega_r + C)\,\omega_r^m$, the product of the quadratic
% and the exponential forms (Kundur Eqs. 7.80, 7.81): `m` = 0 gives the quadratic form and
% `A` = `B` = 0, `C` = 1 the exponential form $T_0\omega_r^m$. When the rotor stops or turns
% backwards ($\omega_r \le 0$) the factor $\omega_r^m$ is taken as $\max(\omega_r, 0)^m$: it is
% 1 everywhere for `m` = 0 and 0 there for `m` > 0, and its derivative is 0 there. For
% 0 < `m` < 1 the derivative grows without bound as $\omega_r$ falls to 0. Subclasses define
% the states and the electrical equations: `induction_1st` (the slip only, the circuit in
% steady state) and `induction_3rd` (the slip and the transient voltage behind the transient
% reactance). Add a motor with `Bus.add_component` and the key `"motor-induction1"` or
% `"motor-induction3"`. Its tag is the bus tag + `"IM"` + a number, e.g. `"B001IM1"`. Its
% power-flow `P` and `Q` are the power injected into the bus, negative for consumption.
%
% **Inputs** (`sv_u`)
% - `T0` [pu]: Load torque constant $T_0$.
% - `Bc` [pu]: Shunt susceptance at the motor terminal (positive: capacitive). Its current
%   $-jB_cV$ is part of the current of the motor (`fcn_I`).
%
% **Equilibrium** (`get_equilibrium`). The slip comes from the power-flow `P` and $|V|$:
% the steady circuit takes the power $-P$ at a slip that solves a quadratic equation. Of
% its two roots, the one on the stable side of the power-slip curve (where the consumed
% power rises with the slip, the root nearer to $s = 0$) is taken; without a real root
% the motor cannot take $-P$ at $|V|$ and `get_equilibrium` stops with
% GUILDA:Component:MotorNoEquilibrium. The same method gives the equilibrium of a power-flow
% `P > 0`, where the machine runs as an induction generator at a negative slip. The input
% `T0` makes the torques balance there.
% The reactive power of the circuit is in general not the power-flow `Q`: the input `Bc`
% supplies the difference, $B_c = (Q - Q_\mathrm{motor})/|V|^2$ with $Q_\mathrm{motor}$ the
% reactive power that the circuit injects (negative), as the compensation of the induction
% motor models of PSS/E. This is the shunt-capacitor way of Milano (Sect. 15.2.1) to match a
% given reactive power. Like the mechanical power of a generator, both are steady inputs
% (`rv_Uequilibrium`): a local controller or an input event may change them.
%
% **Parameters** (`sv_para`, the columns of `tab_parameter.dynamics`; per unit on the
% system base)
% - `Rs` [pu]: Stator resistance.
% - `Xs` [pu]: Stator leakage reactance.
% - `Xm` [pu]: Magnetizing reactance.
% - `Rr` [pu]: Rotor resistance.
% - `Xr` [pu]: Rotor leakage reactance.
% - `H` [s]: Inertia constant of the motor and its load (on the system base).
% - `A`, `B`, `C`: Coefficients of the load torque in $\omega_r^2$, $\omega_r^1$, $\omega_r^0$.
% - `m`: Exponent of the load torque in $\omega_r$.
%
% `Rs`, `Xs` and `Xr` must be nonnegative, `Xm`, `Rr` and `H` positive, `A`, `B`, `C`
% finite and not all 0, and `m` finite and nonnegative. The `parameter` argument of
% `add_component` is a table whose columns include `sv_para`, a scalar struct with some of
% them (a missing field or a NaN value takes the value of the first row of the bundled
% `parameter.csv`, another field stops with an error, `ParameterID` is ignored), a name in
% the column `Name` of `parameter.csv`, or anything else but text (default NaN) for its
% first row. The rows of
% `parameter.csv` are the three typical sets of Kundur Sect. 7.4.3(c) (p. 311), in per unit
% on the rating of the motor, with the load torque $T_0\omega_r^m$ (`A` = `B` = 0, `C` = 1):
% - `LargeIndustrial` (the first row, the default): a large industrial motor, `m` = 2
%   (Kundur's set (ii)). Kundur gives it with a deep-bar rotor and saturation; this model
%   has neither and uses the unsaturated reactances (equal to the saturated ones there), an
%   approximation of that motor.
% - `Commercial`: the aggregate of a feeder that serves mostly commercial loads, `m` = 5
%   (Kundur's set (i)).
% - `SmallIndustrial`: a small industrial motor, `m` = 2 (Kundur's set (iii)).
%
% They are on the system base for a motor whose rating is the system base. Scale them for
% another rating $S$: impedances by $S_\mathrm{base}/S$, `H` by $S/S_\mathrm{base}$.
%
% The motor is not limited: a slip above 1 (the rotor turning backwards) is computed as
% it is. A protection that trips a stalled motor is a trip event of the scenario.
%
% <@Citations>
% - P. Kundur, *Power System Stability and Control*. New York, NY, USA: McGraw-Hill, 1994,
%   Sects. 7.2, 7.4.3, pp. 279–306, 311, ISBN 0-07-035958-X.
% - F. Milano, *Power System Modelling and Scripting* (Power Systems). Berlin Heidelberg,
%   Germany: Springer, 2010, Sect. 15.2.1, pp. 348–349, doi:
%   [10.1007/978-3-642-13669-6](https://doi.org/10.1007/978-3-642-13669-6).
%
% <@Examples>
% ```matlab
% net = PowerNetwork();
% bus = net.add_bus();
% im  = bus.add_component("motor-induction3", "P", -0.5, "Q", -0.2);
% im.tab_parameter.dynamics        % Rs, Xs, Xm, Rr, Xr, H, A, B, C, m (LargeIndustrial)
% im2 = bus.add_component("motor-induction1", "P", -0.2, "Q", -0.1, ...
%                         "parameter", "Commercial");   % a row of parameter.csv by name
% ```
%
% See also component.motor.induction_1st, component.motor.induction_3rd, Bus.add_component

    properties (Constant) % Model definition
        sv_u = ["T0";"Bc"];                                        % Input port names.
        sv_y = strings(0,1);                                       % Output names (none).
        sv_para = ["Rs";"Xs";"Xm";"Rr";"Xr";"H";"A";"B";"C";"m"];  % Dynamic parameter names.
    end

    methods (Access={?Component})
        function obj = abstract(index, parameter, varargin)
            % Create the motor and read its dynamic parameters; called through `Bus.add_component`.
            arguments (Input)
                index      % Number of the tag: the tag is the bus tag + "IM" + index.
                parameter  % Dynamic parameters: a table, a struct with some of sv_para (the rest from the first row of parameter.csv), a name in the Name column of parameter.csv, or NaN for its first row.
            end
            arguments (Input, Repeating)
                varargin  % Options of Bus.add_component, passed on to Component.
            end
            arguments (Output)
                obj  % Induction motor object.
            end
            obj@Component("IM"+index, varargin{:})

            if istable(parameter)
                mp = parameter;
                s_source = "the given table";
            else
                datapath = fullfile(fileparts(mfilename("fullpath")), "parameter.csv");
                dataset  = readtable(datapath, "TextType", "string");
                s_source = "parameter.csv";
                if isstruct(parameter)
                    % the given fields over the first row; a missing field or NaN keeps that row's value
                    mp = dataset(1,:);
                    sv_field = setdiff(string(fieldnames(parameter)), "ParameterID", "stable");
                    sv_bad   = setdiff(sv_field, obj.sv_para, "stable");
                    if ~isempty(sv_bad)
                        error(msg("GUILDA:Component:UnknownParameter", char(strjoin(sv_bad(:)', ", ")), ...
                              char(obj.s_tag), char(strjoin(obj.sv_para', ", "))))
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

            sv_miss = setdiff(obj.sv_para, string(mp.Properties.VariableNames), "stable");
            if ~isempty(sv_miss)
                error(msg("GUILDA:Component:MissingParameter", char(strjoin(sv_miss(:)', ", ")), ...
                          char(obj.s_tag), char(s_source)))
            end
            mp = mp(:,obj.sv_para);

            obj.a_Parameter{cellfun(@(p) p.s_tag=="dynamics", obj.a_Parameter)} = ...
                Parameter(obj, "dynamics", table2struct(mp), @check_motor);
        end
    end

    methods
        [rv_Xequilibrium, rv_Uequilibrium] = get_equilibrium(obj, c_V, c_I, r_P, r_Q)
        PQ = getCompPQ(obj, x, V, u, param)
    end

    methods (Static)
        y = fcn_Y(t, x, V, param, omega0)
        [Cyx,Dyv] = Jacobi_Y(t, x, V, param, omega0)
    end
end


function check_motor(tab, s_owner)
% Check the dynamics of an induction motor before they are stored (Parameter.f_validate).
    for s_name = ["Rs","Xs","Xr"]
        if ~all(tab.(s_name) >= 0 & isfinite(tab.(s_name)))
            error(msg("GUILDA:Component:MotorParameterValue", char(s_owner), s_name + " must be finite and nonnegative"))
        end
    end
    for s_name = ["Xm","Rr","H"]
        if ~all(tab.(s_name) > 0 & isfinite(tab.(s_name)))
            error(msg("GUILDA:Component:MotorParameterValue", char(s_owner), s_name + " must be finite and positive"))
        end
    end
    rm_abc = [tab.A, tab.B, tab.C];
    if ~all(isfinite(rm_abc), "all") || any(all(rm_abc == 0, 2))
        error(msg("GUILDA:Component:MotorParameterValue", char(s_owner), "A, B and C must be finite and not all 0"))
    end
    if ~all(tab.m >= 0 & isfinite(tab.m))
        error(msg("GUILDA:Component:MotorParameterValue", char(s_owner), "m must be finite and nonnegative"))
    end
end
