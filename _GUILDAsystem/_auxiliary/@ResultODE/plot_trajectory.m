function G = plot_trajectory(obj, opt)
% Plot a trajectory of the buses or components.
%
% Draws a trajectory against time [s]: for the buses, the voltage magnitude (Vabs), the
% voltage angle (Vangle) or the power P / Q injected by the components; for the
% components, a state, an input or an output given by its name (e.g. omega, Pmech), with
% one line per component of the selected buses that has it: the columns of
% get_trajectory(Quantity, Bus=Bus, Owner=Owner, Reference=Reference,
% Deviation=Deviation, Unit=Unit, Time=Time). By default it draws Vabs of every bus.
% The only figure of the analysis: simulate draws none (its PlotFcn is a live display
% during the simulation).
%
% It returns the chart G (GraphChart): one line per bus, tagged with the bus tag, or per
% component, tagged with the full component tag. The panel is a time panel: G.set_time(t)
% draws a cursor at t, and G.link(G2) with the graph of plot_spring_model or plot_diagram
% of the same result moves the cursor with its animation.
%
% - Owner, Reference, Deviation, Unit: as in get_trajectory (e.g. Reference="slack",
%   Unit="deg" for the rotor angles in degrees from the slack generator; omega in "Hz" is
%   f0*(1 + omega), omega being the frequency deviation in pu).
% - Time: [t0 t1], the range of the time axis and of the data drawn (default
%   [-Inf Inf]: all the times).
% - Legend: "auto" (default) shows the legend when there are at most 10 lines, "on" and
%   "off" show and hide it.
% - Title: the title of the chart; by default "Time response" (with the reason when the
%   run stopped early). "" for no title.
% - Event=true: shades the intervals of the faults (gray) and draws a dotted vertical
%   line, labeled with the tag of the event, at each time another disturbance of the
%   scenario starts (a trip, an opening, an offset, an input: the columns of
%   output.phases). The events are those of this result, not of the results of Compare.
% - Compare: other results (a cell of ResultODE) drawn on the same axes with the same
%   options. Each result gets its own color, from colororder "gem" (this result first),
%   and the lines of one result share it. Use it with Owner (one unit) or
%   Reference="COI" with Owner="COI" (the center), so that each result has one line;
%   with many lines per result the figure is hard to read.
% - Label: the names of the results, one per result with this result first (default
%   "Result 1", "Result 2", ...). A result with one line has its label as the legend
%   entry; with several lines the entry is the label and the tag. With Compare, the tag of
%   each element is "<label>/<owner tag>" (e.g. for set_style).
% - Limit: values of horizontal reference lines (yline), e.g. a frequency limit.
%
% <@Examples>
% ```matlab
% G = res.plot_trajectory(Quantity="omega");
% G.set_style(G.tab_element.Tag(1), Color="r", LineWidth=2);
% S = res.plot_spring_model();
% G.link(S);
% S.animate();                 % the cursor of G follows
% ```
%
% The display options:
%
% ```matlab
% G = res.plot_trajectory(Quantity="omega", Owner=["B001SG1", "B002SG1"]);   % two generators
% G = res.plot_trajectory(Quantity="omega", Legend="off", Title="Frequency");
% G = res.plot_trajectory(Quantity="delta", Reference="slack", Unit="deg", Time=[0 5]);
% G = res.plot_trajectory(Quantity="Vabs", Event=true);       % fault interval shaded
% G = res.plot_trajectory(Quantity="Pmech", Deviation=true);  % change from the first time
% ```
%
% Several results on one axes:
%
% ```matlab
% G = res1.plot_trajectory(Quantity="omega", Reference="COI", Owner="COI", Unit="Hz", ...
%                          Compare={res2, res3}, Label=["base", "GFL", "VSG"], Limit=49.8);
% G = res1.plot_trajectory(Quantity="delta", Owner="B002SG1", Compare={res2}, ...
%                          Label=["2 circuits", "3 circuits"]);
% ```
%
% See also ResultODE.get_trajectory, GraphChart, ResultODE.plot_spring_model, ResultODE.plot_diagram
    arguments (Input)
        obj
        opt.Quantity  (1,1) string = "Vabs"  % "Vabs", "Vangle", "P", "Q", or a state, input or output name of the components.
        opt.Bus       {mustBeText} = "all"   % Tags of the buses to draw (for a component quantity: the buses of the components); "all" for every bus.
        opt.Owner     {mustBeText} = "all"   % Tags of the owners to draw (buses or components, as get_trajectory); "all" for every owner.
        opt.Reference (1,1) string = "none"  % "none", "COI", "slack", or the tag of a component (as get_trajectory).
        opt.Deviation (1,1) logical = false  % Draw the change from the value at the first time (as get_trajectory).
        opt.Unit      (1,1) string = ""      % "" for the default unit; "rad" | "deg" for delta and Vangle, "pu" | "Hz" for omega.
        opt.Time      (1,2) double = [-Inf Inf]  % [s] [t0 t1]: range of the time axis and of the data drawn.
        opt.Legend    (1,1) string {mustBeMember(opt.Legend, ["auto","on","off"])} = "auto"  % "auto": shown with at most 10 lines; "on"; "off".
        opt.Title     (1,1) string = missing % Title of the chart; missing for the default, "" for none.
        opt.Event     (1,1) logical = false  % Shade the faults and mark the times of the other disturbances of the scenario.
        opt.Compare   (1,:) cell = {}        % Other results (ResultODE) drawn on the same axes, one color per result.
        opt.Label     (:,1) string = strings(0,1)  % Names of the results, this result first; default "Result 1", "Result 2", ...
        opt.Limit     (:,1) double = zeros(0,1)    % Values of horizontal reference lines (yline).
        opt.Parent = []                      % Container (figure, uifigure, uipanel, uitab, uigridlayout) or axes/uiaxes to draw in; [] for a new figure.
    end
    arguments (Output)
        G  % The chart (GraphChart), one line per bus or component (of each result with Compare).
    end
    c_result = [{obj}, opt.Compare];
    n_result = numel(c_result);
    for k = 2:n_result
        if ~isa(c_result{k}, "ResultODE")
            error(msg("GUILDA:ResultODE:CompareResult", num2str(k - 1), class(c_result{k})));
        end
    end
    sv_name = opt.Label;
    if isempty(sv_name)
        sv_name = "Result " + string(1:n_result).';
    elseif numel(sv_name) ~= n_result
        error(msg("GUILDA:ResultODE:CompareLabel", num2str(numel(sv_name)), num2str(n_result)));
    end
    l_label = ~isempty(opt.Label) || n_result > 1;
    rm_gem = orderedcolors("gem");

    % One series per result: the same columns as get_trajectory
    c_series = cell(1, n_result);
    for k = 1:n_result
        tab = c_result{k}.get_trajectory(opt.Quantity, Bus=opt.Bus, Owner=opt.Owner, Reference=opt.Reference, ...
            Deviation=opt.Deviation, Unit=opt.Unit, Time=opt.Time);
        if k == 1
            tab_self = tab;
        end
        sv_tag = reshape(string(tab.Properties.VariableNames(2:end)), [], 1);
        sv_legend = sv_tag;
        if l_label && isscalar(sv_tag)
            sv_legend = sv_name(k);
        elseif l_label
            sv_legend = sv_name(k) + " " + sv_tag;
        end
        if n_result > 1
            sv_tag = sv_name(k) + "/" + sv_tag;
        end
        rm_color = NaN(1, 3);
        if n_result > 1
            rm_color = rm_gem(mod(k - 1, height(rm_gem)) + 1, :);
        end
        c_series{k} = struct("rv_x", reshape(tab.t, 1, []), "rm_y", tab{:, 2:end}, "sv_tag", sv_tag, ...
            "sv_legend", sv_legend, "rm_color", rm_color, "r_lineWidth", 1.2);
    end

    s_unit = string(tab_self.Properties.VariableUnits{2});
    sv_base = dictionary(["Vabs", "Vangle", "P", "Q"], ["|V|", "\angle V", "P", "Q"]);
    s_label = opt.Quantity;
    if isKey(sv_base, s_label)
        s_label = sv_base(s_label);
    end
    if s_unit ~= ""
        s_label = s_label + " [" + s_unit + "]";
    end

    s_title = opt.Title;
    if ismissing(s_title)
        s_title = "Time response";
        if obj.flag == 0
            s_title = s_title + " - stopped by TimeLimit";
        elseif ~obj.l_success
            s_title = s_title + " - stopped by the solver";
        end
    end
    n_line = sum(cellfun(@(s) numel(s.sv_tag), c_series));
    s_legendLocation = "best";
    if opt.Legend == "off" || (opt.Legend == "auto" && n_line > 10)
        s_legendLocation = "none";
    end
    rv_xlim = [];
    if any(isfinite(opt.Time)) && ~isempty(obj.rv_t)
        rv_xlim = [max(opt.Time(1), obj.rv_t(1)), min(opt.Time(2), obj.rv_t(end))];
        if rv_xlim(1) >= rv_xlim(2)
            rv_xlim = [];
        end
    end

    % Reference lines: the limits, and the starts of the disturbances other than faults
    sct_ref = struct("s_axis", {}, "r_value", {}, "s_label", {}, "rv_color", {}, "s_lineStyle", {});
    for r = reshape(opt.Limit, 1, [])
        sct_ref(end+1) = struct("s_axis", "y", "r_value", r, "s_label", "", "rv_color", [0.85 0.33 0.10], "s_lineStyle", "--"); %#ok<AGROW>
    end
    rm_fault = zeros(0, 2);
    if opt.Event && isfield(obj.output, "phases") && istable(obj.output.phases) && ~isempty(tab_self.t)
        tab_ph = obj.output.phases;
        rv_range = [tab_self.t(1), tab_self.t(end)];
        if ~isempty(rv_xlim)
            rv_range = rv_xlim;
        end
        for s_ev = reshape(string(tab_ph.Properties.VariableNames(3:end)), 1, [])
            if startsWith(s_ev, "NoAction")
                continue
            end
            lv_on = reshape(tab_ph.(s_ev), [], 1);
            iv_start = find(lv_on & ~[false; lv_on(1:end-1)]);
            if startsWith(s_ev, "Fault")
                iv_end = find(lv_on & ~[lv_on(2:end); false]);
                rm_fault = [rm_fault; tab_ph.t1(iv_start), tab_ph.t2(iv_end)]; %#ok<AGROW>
            else
                for r = reshape(tab_ph.t1(iv_start), 1, [])
                    if r >= rv_range(1) && r <= rv_range(2)
                        sct_ref(end+1) = struct("s_axis", "x", "r_value", r, "s_label", s_ev, ...
                            "rv_color", [0.4 0.4 0.4], "s_lineStyle", ":"); %#ok<AGROW>
                    end
                end
            end
        end
        rm_fault = [max(rm_fault(:,1), rv_range(1)), min(rm_fault(:,2), rv_range(2))];
        rm_fault = rm_fault(rm_fault(:,1) < rm_fault(:,2), :);
    end

    rv_t = reshape(tab_self.t, 1, []);
    sct = struct();
    sct.rv_t       = rv_t;
    sct.sct_panel  = struct("s_title", s_title, "s_xlabel", "t [s]", "s_ylabel", s_label, "l_time", true, ...
        "rv_xlim", rv_xlim, "s_legendLocation", s_legendLocation);
    sct.sct_series = [c_series{:}];
    if ~isempty(sct_ref)
        sct.sct_refline = sct_ref;
    end
    G = GraphChart(sct, Parent=opt.Parent);
    for k = 1:height(rm_fault)          % the faults: shaded behind the lines, no clicks
        h = xregion(G.ax(1), rm_fault(k, 1), rm_fault(k, 2), "FaceColor", [0.5 0.5 0.5], "FaceAlpha", 0.15);
        set(h, "HandleVisibility", "off", "PickableParts", "none", "Tag", "EventFault");
    end
end
