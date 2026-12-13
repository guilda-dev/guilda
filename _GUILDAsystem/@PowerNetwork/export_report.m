function s_file = export_report(obj, Folder, opt)
% Write an HTML report of the model of the network, to check it in a browser.
%
% Makes a new folder `GUILDAreport_<tag>_<yyyyMMdd_HHmmss>` in Folder (default:
% `_GUILDAexport` of the GUILDA folder, made when missing), with the tag of the network
% (characters other than letters, digits, - and _ replaced by _) and the time; when such a
% folder exists already (two reports in one second), `_2`, `_3`, ... is added. It writes
% there one page `index.html` with the figures of the network diagram (`diagram.gif` and
% `diagram_values.gif`, or `.png`) and `connection.png`, and a copy of KaTeX in `katex`
% (the files that the reference pages use, from `_GUILDAdoc/vendor/katex`), so that the
% page opens offline, without a CDN. The sections, in this order:
%
% 1. Overview: the tag, Hz and baseMVA of the network, the slack bus, the number of
%    buses, branches, components and controllers, the generation, load and loss at the
%    equilibrium, and the models used (links to their cards)
% 2. Network diagram: `plot_diagram` of the equilibrium, beside two tabs of tables to
%    compare with it: the buses (type, power-flow settings and |V|, ∠V at the
%    equilibrium) and the branches (G, B, Ysvd and the flows into both ends). Two images,
%    switched by buttons: the branches colored by |I| with the bus tags, and the buses
%    colored by |V| with the tag and |V| of each bus. The caption of each tells what the
%    colors, the widths, the markers and the moving dots show, from the settings of the
%    diagram.
% 3. Buses: slack bus, components and the parameters (powerflow, dynamics, operation)
% 4. Branches: end buses and the parameters (dynamics, operation)
% 5. Models: one card for each model key used in the network (components, local
%    controllers, global controllers, branches), with the equations of the help of its
%    class (`GUILDA.disp_equations`) and three tabs: the equilibrium of all its instances
%    (one row per instance: the states x, the inputs u and uc and the outputs y and yc of
%    `get_variable_map`; for a component also |V|, ∠V, |I|, P and Q at its bus, for a
%    branch the flows), its dynamics parameters and the variables of the help
% 6. Equilibrium: bus voltages and injections, the power of the components and the branch
%    flows at the equilibrium of initialize, and every row of `get_variable_map` with its
%    equilibrium value
% 7. Signal connections: `plot_connection`
% 8. Inputs and outputs: `disp_io` of each component and local controller at the
%    equilibrium, one collapsible table per element
% 9. Validation: the PASS / FAIL / NOT CHECKED counts and the summary of
%    `validate(false)`; the FAIL rows are highlighted
%
% The page has a fixed bar with the section and the model card in view, a table of
% contents that follows the scrolling, a band at the head of each section and cards
% colored by the kind of the model. A click on a column header sorts the table by that
% column.
%
% The diagram images are animated GIFs: the flow dots of the diagram (see
% GraphNetDiagram) are moved by step_flow between the frames (about 1.8 s, looped), drawn
% in an invisible figure. When the frames cannot be captured, a still PNG is written
% instead and the caption says so. The figures are closed.
%
% With Open=true (default: OpenReport of the "UserInterface" settings, see GUILDA.setting)
% the page is opened in the web browser of the system when it is written; never with
% matlab -batch.
%
% Progress (default: ReportProgress of the "Export" settings) shows the progress in a dialog
% ("dialog", true), in the Command Window ("disp") or not ("none", false). The stages are
% Checking the network (validate and the tables of the network; not measured), Network
% diagram (the frames of the two images, "image 1 of 2: frame 12 of 30"), Model cards
% ("card 3 of 12: <model key>"), Signal connections (not measured), Inputs and outputs
% ("table 5 of 40: <tag>") and Writing the page (not measured); their shares of the bar
% follow the numbers of frames, cards and tables. The dialog closes at the end, also on
% an error.
%
% The network must be up to date: before net.initialize(), or after an edit that made the
% network, a component or a controller stale, it stops with
% GUILDA:PowerNetwork:ReportStale ("Run net.initialize() first"). Folder is made when it
% is missing and its parent exists (else GUILDA:PowerNetwork:ReportNoParentFolder). It must
% not be the GUILDA folder itself nor in one of its folders of GUILDA (_GUILDA*, @* and +*,
% except _GUILDAexport), compared after resolving a relative path, .. and symbolic links:
% GUILDA:PowerNetwork:ReportSystemFolder. Nothing is written when it stops. The network
% is not changed.
%
% <@Examples>
% ```matlab
% net = network.Tutorial10bus();
% net.initialize();
% s_file = net.export_report();                              % _GUILDAexport/GUILDAreport_..., opened
% s_file = net.export_report(tempdir, Open=false);           % in tempdir, not opened
% web(s_file, "-browser")
% ```
%
% See also PowerNetwork.validate, GUILDA.disp_equations, Component.disp_io, PowerNetwork.plot_diagram, PowerNetwork.plot_connection, GUILDA.setting
%
% <@Group> Queries and checks
    arguments (Input)
        obj
        Folder (1,1) string = fullfile(GUILDA.pwd, "_GUILDAexport")    % Folder in which the report folder is made (made when missing; its parent must exist).
        opt.Open (1,1) logical = GUILDA.config("UserInterface", "OpenReport")  % Open the page in the web browser when it is written (not with matlab -batch).
        opt.Progress {mustBeProgress} = GUILDA.config("Export", "ReportProgress")  % "dialog", "disp" or "none" (true: "dialog", false: "none").
    end
    arguments (Output)
        s_file (1,1) string  % Absolute path of the written index.html.
    end
    simulateFcn_check(obj, "GUILDA:PowerNetwork:ReportStale");

    % Folder: an absolute path without .., . and symbolic links (java resolves a relative path
    % against its own folder, so it gets the absolute one), outside the folders of GUILDA
    s_root = GUILDA.pwd();
    if ~java.io.File(Folder).isAbsolute()
        Folder = fullfile(pwd, Folder);
    end
    Folder = string(java.io.File(Folder).getCanonicalPath());
    s_rootC = string(java.io.File(s_root).getCanonicalPath());
    if startsWith(Folder + filesep, s_rootC + filesep, IgnoreCase=ispc || ismac)
        s_rel = extractAfter(Folder, strlength(s_rootC));
        s_top = extractBefore(strip(s_rel, "left", filesep) + filesep, filesep);
        if s_rel == "" || (~strcmpi(s_top, "_GUILDAexport") && ~isempty(regexp(s_top, "^(_GUILDA|@|\+)", "once")))
            error(msg("GUILDA:PowerNetwork:ReportSystemFolder", Folder, s_rootC));
        end
    end
    if ~isfolder(Folder)
        if ~isfolder(fileparts(Folder))
            error(msg("GUILDA:PowerNetwork:ReportNoParentFolder", Folder));
        end
        mkdir(Folder);
    end
    s_name = "GUILDAreport_" + regexprep(obj.s_tag, "[^A-Za-z0-9_-]", "_") + "_" + ...
        string(datetime("now", Format="yyyyMMdd_HHmmss"));
    s_out = fullfile(Folder, s_name);
    for k = 2:1000                     % a report of the same second: the next free number
        if ~isfolder(s_out) && ~isfile(s_out)
            break
        end
        s_out = fullfile(Folder, s_name + "_" + k);
    end
    mkdir(s_out);
    Folder = s_out;

    % Progress: the shares of the stages follow their numbers of units (frames, cards,
    % tables) times about the time of one unit [s] (measured on IEEE68bus and Tutorial10bus;
    % validate and plot_connection grow with the number of elements)
    tab_elem = obj.get_element_table();
    sv_kind  = ["component", "local", "global", "branch"];
    n_frame  = 30;                                   % frames of each of the two diagram images
    n_card   = numel(unique(tab_elem.Key(ismember(tab_elem.Kind, sv_kind))));
    n_io     = sum(ismember(tab_elem.Kind, ["component", "local"]));
    prog = ProgressGUILDA(opt.Progress, "Model report", Stages=["Checking the network", "Network diagram", ...
        "Model cards", "Signal connections", "Inputs and outputs", "Writing the page"], ...
        Weights=[4 + 0.15 * n_io, 0.2 * 2 * n_frame, 0.5 + 0.25 * n_card, 1 + 0.04 * n_io, 0.4 * n_io, 0.1]);
    c_prog = onCleanup(@() delete(prog));
    prog.set_stage(1, "validate, get_variable_map and the equilibrium tables");
    copyfile(fullfile(s_root, "_GUILDAdoc", "vendor", "katex"), fullfile(Folder, "katex"));

    flag     = obj.validate(false);
    tab_val  = flag.summary;
    tab_map  = obj.get_variable_map();
    sv_kindName = ["Components", "Local controllers", "Global controllers", "Branches"];
    sv_kindOne  = ["Component", "Local controller", "Global controller", "Branch"];
    c_sec = cell(9, 1);   % HTML of each section

    % Equilibrium values used by several sections
    sv_busTag = string(obj.a_Bus);
    cv_V = obj.cv_Vequilibrium;
    cv_S = cv_V .* conj(obj.cv_Iequilibrium);
    tab_comp = tab_elem(tab_elem.Kind == "component", ["Tag", "Key", "Bus"]);
    cv_Sc = arrayfun(@(s) obj.get_element(s).c_Vequilibrium * conj(obj.get_element(s).c_Iequilibrium), tab_comp.Tag);
    tab_comp.P = real(cv_Sc);
    tab_comp.Q = imag(cv_Sc);
    tab_comp.Properties.RowNames = {};
    tab_br = tab_elem(tab_elem.Kind == "branch", ["Tag", "Key", "From", "To"]);
    tab_br.Properties.RowNames = {};
    a_br = obj.a_Branch;
    sm_flow = zeros(numel(a_br), 6);
    for k = 1:numel(a_br)
        rv_S = a_br{k}.cv_Vequilibrium .* conj(a_br{k}.cv_Iequilibrium);
        sm_flow(k, :) = [real(rv_S(1)), imag(rv_S(1)), real(rv_S(2)), imag(rv_S(2)), real(sum(rv_S)), imag(sum(rv_S))];
    end

    % Models used: keys by kind (components first), then in model order
    lv_model = ismember(tab_elem.Kind, sv_kind);
    [~, i_kind] = ismember(tab_elem.Kind, sv_kind);
    [~, i_order] = sort(i_kind(lv_model));
    sv_keyAll = tab_elem.Key(lv_model);
    [sv_key, i_first] = unique(sv_keyAll(i_order), "stable");
    i_first = i_order(i_first);
    sv_cls  = tab_elem.Class(lv_model);
    sv_mk   = tab_elem.Kind(lv_model);
    rv_cnt  = arrayfun(@(s) sum(tab_elem.Key(lv_model) == s), sv_key);
    tab_models = table(sv_key, sv_cls(i_first), sv_mk(i_first), rv_cnt, ...
        VariableNames=["Key", "Class", "Kind", "Count"]);

    % 1. Overview
    n_pass = sum(tab_val.Status == "PASS");
    n_fail = sum(tab_val.Status == "FAIL");
    n_nc   = sum(tab_val.Status == "NOT CHECKED");
    sm_card = ["Buses", numel(obj.a_Bus); "Branches", numel(obj.a_Branch)];
    for k = 1:3
        sm_card(end+1, :) = [sv_kindName(k), sum(tab_elem.Kind == sv_kind(k))]; %#ok<AGROW>
    end
    sm_card = [sm_card
        "Generation P [pu]", compose("%.4g", sum(tab_comp.P(tab_comp.P > 0)))
        "Load P [pu]",       compose("%.4g", -sum(tab_comp.P(tab_comp.P < 0)))
        "Loss P [pu]",       compose("%.4g", sum(sm_flow(:, 5)))];
    s_cards = join(compose('<div class="card"><div class="v">%s</div><div class="k">%s</div></div>', ...
        sm_card(:,2), esc(sm_card(:,1))), newline);
    s_slack = join(sv_busTag(cellfun(@(b) b.l_isSlack, obj.a_Bus)), ", ");
    sv_chip = strings(0, 1);
    for k = 1:numel(sv_kind)
        lv_k = tab_models.Kind == sv_kind(k);
        if any(lv_k)
            sv_chip(end+1) = "<div class=""chips""><span class=""chips-k"">" + sv_kindName(k) + "</span>" + ...
                join(compose('<a class="chip kind-%s" href="#model-%s">%s<span>&times;%d</span></a>', ...
                sv_kind(k), anchor(tab_models.Key(lv_k)), esc(tab_models.Key(lv_k)), tab_models.Count(lv_k)), "") + "</div>"; %#ok<AGROW>
        end
    end
    c_sec{1} = join([
        "<header class=""hero""><div class=""eyebrow"">GUILDA model report</div>"
        "<h1>" + esc(obj.s_tag) + "</h1>"
        "<dl class=""facts""><dt>Frequency</dt><dd>" + obj.tab_parameter.base.Hz + " Hz</dd>" + ...
            "<dt>Base power</dt><dd>" + obj.tab_parameter.base.baseMVA + " MVA</dd>" + ...
            "<dt>Slack bus</dt><dd>" + esc(s_slack) + "</dd>" + ...
            "<dt>Written</dt><dd>" + esc(string(datetime("now", Format="yyyy-MM-dd HH:mm"))) + "</dd></dl>"
        "<p class=""note"">Written by PowerNetwork.export_report. Values are per unit on the system base " + ...
            "at the equilibrium of initialize, unless a unit is given. The results of validate are in " + ...
            "<a href=""#validation"">9. Validation</a>.</p></header>"
        "<div class=""cards"">" + s_cards + "</div>"
        "<h3>Models used</h3>"
        "<p class=""note"">Number of instances of each model key; a click opens its card in 5. Models.</p>"
        join(sv_chip, newline)], newline);

    % 2. Network diagram: two images (|I| with bus tags, |V| with the bus tags and |V|) and the
    %    tables to compare; a larger figure for more than 30 buses, so that the labels stay apart
    prog.set_stage(2, "plot_diagram of the equilibrium");
    rv_size = [900 720];
    if numel(obj.a_Bus) > 30
        rv_size = [1400 1150];
    end
    fig = figure(Visible="off", Position=[0 0 rv_size], Color="w");
    c_fig = onCleanup(@() delete(fig(isgraphics(fig))));   % also on an error
    G = obj.plot_diagram(Parent=fig, State="equilibrium", LabelFontSize=8);
    sv_img = ["diagram", "diagram_values"];
    sv_cap = strings(1, 2);
    sv_label = ["bus tags", "bus tag and |V| [pu] of each bus"];
    for k = 1:2
        if k == 2
            G.BusColorMode = "V";
            G.LabelMode = "user";
            G.BusLabel = sv_busTag + newline + compose("|V|=%.4f", abs(cv_V));
            G.ComponentLabel = strings(height(tab_comp), 1);
        end
        l_gif = write_diagram(G, fig, fullfile(Folder, sv_img(k)), n_frame, ...
            @(i) prog.update(((k - 1)*n_frame + i) / (2*n_frame), sprintf("image %d of 2: frame %d of %d", k, i, n_frame)));
        sv_img(k) = sv_img(k) + ".png";
        if l_gif
            sv_img(k) = replace(sv_img(k), ".png", ".gif");
        end
        sv_cap(k) = diagram_caption(G, fig, l_gif, sv_label(k));
    end
    delete(fig);
    sct_pf = obj.get_pf_condition(Display=false);
    tab_pfBus = table(sv_busTag, sct_pf.Bus.Type, sct_pf.Bus.P, sct_pf.Bus.Q, sct_pf.Bus.V, rad2deg(sct_pf.Bus.Varg), ...
        abs(cv_V), rad2deg(angle(cv_V)), VariableNames=["Bus", "Type", "P", "Q", "|V|", "∠V", "|V| ", "∠V "]);
    sv_grpBus = ["", "", "Setting", "Setting", "Setting", "Setting", "Equilibrium", "Equilibrium"];
    if height(tab_br) > 0
        tab_rx = obj.get_parameter("dynamics", Class="Branch");
        cv_y = 1 ./ (tab_rx.R + 1j*tab_rx.X);
        rv_ysvd = cellfun(@(b) max(svd(b.get_admittance_matrix())), a_br);
        tab_pfBr = [tab_br(:, ["Tag", "From", "To"]), table(real(cv_y), imag(cv_y), rv_ysvd(:), ...
            VariableNames=["G", "B", "Ysvd"]), array2table(sm_flow(:, 1:4), VariableNames=["P from", "Q from", "P to", "Q to"])];
        s_pfBr = html_table(tab_pfBr, Group=["", "", "", "Series admittance", "Series admittance", "", ...
            "Flow into the branch", "Flow into the branch", "Flow into the branch", "Flow into the branch"]) + ...
            "<p class=""note"">G + jB = 1/(R + jX). Ysvd: the largest singular value of the 2&times;2 " + ...
            "admittance matrix of the branch (the branch width). P, Q: into the branch at the from and to end.</p>";
    else
        s_pfBr = "<p class=""note"">The network has no branches.</p>";
    end
    c_sec{2} = join([
        "<div class=""split"">"
        "<div class=""figpane"">"
        "<div class=""seg"" role=""group""><button class=""on"" data-img=""0"">Bus tags, |I| colors</button>" + ...
            "<button data-img=""1"">|V| values and colors</button></div>"
        compose('<figure%s data-img="%d"><a href="%s" target="_blank" title="Open the image at full size"><img src="%s" alt="Network diagram"></a><figcaption>%s</figcaption></figure>', ...
            ["", " hidden"]', (0:1)', sv_img', sv_img', sv_cap')
        "</div>"
        "<div class=""tabset side"">"
        "<div class=""tabs""><button class=""on"" data-tab=""bus"">Buses (" + numel(obj.a_Bus) + ")</button>" + ...
            "<button data-tab=""branch"">Branches (" + numel(a_br) + ")</button></div>"
        "<div class=""tabpanel"" data-tab=""bus"">" + html_table(tab_pfBus, Group=sv_grpBus) + ...
            "<p class=""note"">Setting: get_pf_condition (P, Q summed over the components; |V| of a PV or slack bus; " + ...
            "∠V [deg] of the slack bus; — where the type does not set it). Equilibrium: |V| and ∠V [deg].</p></div>"
        "<div class=""tabpanel"" data-tab=""branch"" hidden>" + s_pfBr + "</div>"
        "</div></div>"], newline);

    % 3. Buses
    sv_busComp = cellfun(@(b) join([strings(1,0), string(b.a_Component(:)')], ", "), obj.a_Bus);
    tab_bus = table(sv_busTag, cellfun(@(b) b.l_isSlack, obj.a_Bus), sv_busComp, ...
        VariableNames=["Tag", "Slack", "Components"]);
    for s_group = ["powerflow", "dynamics", "operation"]
        tab_bus = [tab_bus, param_table(obj, s_group, "Bus")]; %#ok<AGROW>
    end
    c_sec{3} = html_table(tab_bus);

    % 4. Branches
    if height(tab_br) > 0
        tab_brp = tab_br;
        for s_group = ["dynamics", "operation"]
            tab_brp = [tab_brp, param_table(obj, s_group, "Branch")]; %#ok<AGROW>
        end
        c_sec{4} = html_table(tab_brp);
    else
        c_sec{4} = "<p class=""note"">The network has no branches.</p>";
    end

    % 5. Models: a card per key with the equations and the tabs equilibrium / parameters / variables
    prog.set_stage(3, "Equations of the " + n_card + " model keys (GUILDA.disp_equations)");
    tab_eq = GUILDA.disp_equations(sv_key);
    i_card = 0;
    sv_html = "<div class=""tools""><button data-toggle=""open"" data-target=""models"">Expand all</button>" + ...
        "<button data-toggle=""close"" data-target=""models"">Collapse all</button></div>";
    sv_tocModel = strings(0, 1);
    for k = 1:numel(sv_kind)
        lv_k = tab_models.Kind == sv_kind(k);
        if ~any(lv_k)
            continue
        end
        sv_html(end+1) = "<h3 class=""kindhead kind-" + sv_kind(k) + """>" + sv_kindName(k) + "</h3>"; %#ok<AGROW>
        sv_tocModel(end+1) = "<li class=""toc-kind"">" + sv_kindName(k) + "</li>" + ...
            join(compose('<li><a class="kind-%s" href="#model-%s">%s</a></li>', sv_kind(k), ...
            anchor(tab_models.Key(lv_k)), esc(tab_models.Key(lv_k))), ""); %#ok<AGROW>
        for i = find(lv_k)'
            s_key = tab_models.Key(i);
            i_card = i_card + 1;
            prog.update((i_card - 1) / n_card, sprintf("card %d of %d: %s", i_card, n_card, s_key));
            lv_inst = lv_model & tab_elem.Key == s_key;
            sv_inst = tab_elem.Tag(lv_inst);
            s_plural = "";
            if numel(sv_inst) > 1
                s_plural = "s";
            end
            sv_card = "<details class=""model kind-" + sv_kind(k) + """ id=""model-" + anchor(s_key) + ...
                """ data-crumb=""" + esc(s_key) + """ open><summary><span class=""badge"">" + sv_kindOne(k) + ...
                "</span><span class=""mkey"">" + esc(s_key) + "</span><code>" + esc(tab_models.Class(i)) + ...
                "</code><span class=""count"">" + numel(sv_inst) + " instance" + s_plural + ...
                "</span></summary><div class=""mbody"">" + ...
                "<p class=""inst""><b>Instances:</b> " + esc(join(sv_inst, ", ")) + "</p>";
            sv_tex = tab_eq.Equations{i};
            if isempty(sv_tex)
                sv_card(end+1) = "<p class=""note"">No equations in the help of this class.</p>"; %#ok<AGROW>
            else
                sv_card(end+1) = "<div class=""eqs"">" + join("<div class=""math"" data-tex=""" + esc(sv_tex) + """></div>", newline) + "</div>"; %#ok<AGROW>
            end
            % Equilibrium of all instances: one row per instance
            [tab_e, sv_grp] = model_equilibrium(obj, sv_kind(k), sv_inst, tab_elem.Bus(lv_inst), tab_map, tab_comp, tab_br, sm_flow);
            s_eq = html_table(tab_e, Group=sv_grp) + "<p class=""note"">" + ...
                "x: states, u: inputs, uc: inputs of a controller, y: outputs, yc: outputs of a controller " + ...
                "(get_variable_map). Terminal: |V|, ∠V [deg] of the bus, |I| and P, Q injected into the bus.</p>";
            if width(tab_e) <= 1
                s_eq = "<p class=""note"">No equilibrium values (no variables in get_variable_map).</p>";
            end
            if any(arrayfun(@(s) width(obj.get_element(s).tab_parameter.dynamics) > 0, sv_inst))
                tab_p = obj.get_parameter("dynamics", Key=s_key);
                tab_p = addvars(tab_p, string(tab_p.Properties.RowNames), Before=1, NewVariableNames="Tag");
                tab_p.Properties.RowNames = {};
                s_par = html_table(tab_p) + "<p class=""note"">tab_parameter.dynamics of each instance.</p>";
            else
                s_par = "<p class=""note"">No dynamics parameters.</p>";
            end
            if height(tab_eq.Variables{i}) > 0
                s_var = html_table(tab_eq.Variables{i}) + "<p class=""note"">Variables listed in the help of the class.</p>";
            else
                s_var = "<p class=""note"">No variables in the help of this class.</p>";
            end
            sv_card(end+1) = "<div class=""tabset""><div class=""tabs"">" + ...
                "<button class=""on"" data-tab=""eq"">Equilibrium</button><button data-tab=""par"">Parameters</button>" + ...
                "<button data-tab=""var"">Variables</button></div>" + ...
                "<div class=""tabpanel"" data-tab=""eq"">" + s_eq + "</div>" + ...
                "<div class=""tabpanel"" data-tab=""par"" hidden>" + s_par + "</div>" + ...
                "<div class=""tabpanel"" data-tab=""var"" hidden>" + s_var + "</div></div></div></details>"; %#ok<AGROW>
            sv_html(end+1) = join(sv_card, newline); %#ok<AGROW>
        end
    end
    c_sec{5} = join(sv_html, newline);
    prog.update(1, sprintf("card %d of %d", n_card, n_card));

    % 6. Equilibrium
    tab_v = table(sv_busTag, abs(cv_V), rad2deg(angle(cv_V)), real(cv_S), imag(cv_S), ...
        VariableNames=["Bus", "|V|", "angle [deg]", "P injection", "Q injection"]);
    tab_flow = [tab_br(:, ["Tag", "From", "To"]), array2table(sm_flow, ...
        VariableNames=["Pfrom", "Qfrom", "Pto", "Qto", "Ploss", "Qloss"])];
    c_sec{6} = join([
        "<h3>Bus voltages and injections</h3>"
        html_table(tab_v)
        "<h3>Power of the components</h3>"
        "<p class=""note"">Power injected into the bus by each component.</p>"
        html_table(tab_comp)
        "<h3>Branch flows</h3>"
        "<p class=""note"">Power into the branch at the from and to ends; the loss is their sum.</p>"
        html_table(tab_flow)
        "<h3>Variable map at the equilibrium</h3>"
        "<p class=""note"">Every row of net.get_variable_map() (states, bus voltages, inputs and outputs).</p>"
        html_table(tab_map(:, ["Index", "Kind", "Owner", "Name", "Label", "Bus", "Equilibrium"]))], newline);

    % 7. Signal connections (plot_connection), at about 40 px per unit of the layout
    prog.set_stage(4, "plot_connection");
    fig = figure(Visible="off", Position=[0 0 1100 800]);
    c_fig = onCleanup(@() delete(fig(isgraphics(fig))));
    G = obj.plot_connection(Parent=fig);
    ax = G.ax(1);
    fig.Position = [0 0 max(40 * diff(ax.XLim), 900), max(40 * diff(ax.YLim) + 90, 400)];
    exportgraphics(ax, fullfile(Folder, "connection.png"), Resolution=150);
    delete(fig);
    c_sec{7} = "<figure class=""wide""><img src=""connection.png"" alt=""Signal connections"">" + ...
        "<figcaption>PowerNetwork.plot_connection(): local (blue), global (orange) and observe (green, dashed) signals.</figcaption></figure>";

    % 8. Inputs and outputs of each component and local controller
    sv_html = "<div class=""tools""><button data-toggle=""open"" data-target=""io"">Expand all</button>" + ...
        "<button data-toggle=""close"" data-target=""io"">Collapse all</button></div>";
    iv_io = find(tab_val.Kind ~= "GlobalController")';
    prog.set_stage(5, "disp_io of " + numel(iv_io) + " components and local controllers");
    for i_io = 1:numel(iv_io)
        k = iv_io(i_io);
        s_tag = tab_val.Tag(k);
        prog.update((i_io - 1) / numel(iv_io), sprintf("table %d of %d: %s", i_io, numel(iv_io), s_tag));
        s_cls = "";
        if tab_val.Status(k) == "FAIL"
            s_cls = " class=""fail""";
        end
        sv_html(end+1) = "<details><summary" + s_cls + ">" + esc(s_tag) + "<span class=""cls"">" + ...
            esc(tab_val.Class(k)) + "</span></summary>" + html_table(obj.get_element(s_tag).disp_io()) + "</details>"; %#ok<AGROW>
    end
    c_sec{8} = join(sv_html, newline);
    prog.update(1);

    % 9. Validation
    s_fail = "good";
    if n_fail > 0
        s_fail = "bad";
    end
    c_sec{9} = "<div class=""cards"">" + ...
        compose('<div class="card good"><div class="v">%d</div><div class="k">PASS</div></div>', n_pass) + ...
        compose('<div class="card %s"><div class="v">%d</div><div class="k">FAIL</div></div>', s_fail, n_fail) + ...
        compose('<div class="card"><div class="v">%d</div><div class="k">NOT CHECKED</div></div>', n_nc) + "</div>" + newline + ...
        sprintf("<p class=""note"">PowerNetwork.validate(false): %d PASS, %d FAIL, %d NOT CHECKED.</p>", ...
        n_pass, n_fail, n_nc) + newline + html_table(tab_val, Fail=tab_val.Status == "FAIL");

    % Page
    prog.set_stage(6, "index.html");
    sv_id    = ["overview", "diagram", "buses", "branches", "models", "equilibrium", "connection", "io", "validation"];
    sv_title = ["Overview", "Network diagram", "Buses", "Branches", "Models", "Equilibrium", ...
                "Signal connections", "Inputs and outputs", "Validation"];
    sv_lead  = [""
        "The equilibrium on the single-line diagram, beside the values to compare with it."
        "Every bus: slack bus, components and the parameters (powerflow, dynamics, operation)."
        "Every branch: end buses and the parameters (dynamics, operation)."
        "One card per model key: the equations of its class and, for all its instances, the equilibrium, the parameters and the variables."
        "Bus voltages, power of the components, branch flows and the full variable map at the equilibrium."
        "Signals between the components and the controllers."
        "PowerNetwork.disp_io of each component and local controller at the equilibrium."
        "Checks of PowerNetwork.validate(false) for every element."];
    sv_toc = string(compose('<li><a href="#%s"><span class="n">%d</span>%s</a>', sv_id', (1:9)', sv_title'));
    sv_toc(5) = sv_toc(5) + "<ul class=""sub"">" + join(sv_tocModel, "") + "</ul>";
    s_toc  = "<ol>" + join(sv_toc + "</li>", "") + "</ol>";
    sv_body = strings(9, 1);
    for k = 1:9
        s_head = "";
        if k > 1
            s_head = "<div class=""band""><span class=""n"">" + k + "</span><h2>" + sv_title(k) + "</h2>" + ...
                "<p>" + esc(sv_lead(k)) + "</p></div>";
        end
        sv_body(k) = "<section id=""" + sv_id(k) + """ data-crumb=""" + k + ". " + sv_title(k) + """>" + ...
            s_head + newline + c_sec{k} + newline + "</section>";
    end
    s_page = fileread(fullfile(s_root, "_GUILDAsystem", "resources", "report", "template.html"));
    s_page = replace(string(s_page), ["{{TITLE}}", "{{TAG}}", "{{TOC}}", "{{BODY}}"], ...
        ["Model report: " + esc(obj.s_tag), esc(obj.s_tag), s_toc, join(sv_body, newline)]);
    s_file = string(fullfile(Folder, "index.html"));
    writelines(s_page, s_file, Encoding="UTF-8");
    s_file = string(java.io.File(s_file).getCanonicalPath());
    prog.update(1, "Written: " + s_file);
    if opt.Open && ~batchStartupOptionUsed
        web(s_file, "-browser");
    end
end


function l_gif = write_diagram(G, fig, s_base, n_frame, f_frame)
    % Write the diagram as an animated GIF (the flow dots moved by step_flow), or a PNG when frames cannot be captured
    arguments (Input)
        G                    % The diagram. <@Type> GraphNetDiagram
        fig                  % Its invisible figure. <@Type> matlab.ui.Figure
        s_base (1,1) string  % Path of the file without the extension.
        n_frame (1,1) double % Number of frames of the GIF.
        f_frame              % Called as f_frame(k) when frame k is written (progress). <@Type> function_handle
    end
    arguments (Output)
        l_gif (1,1) logical  % True for <s_base>.gif, false for <s_base>.png.
    end
    r_dt    = 0.06;   % [s] time between frames: the dots move as on the screen
    rv_px   = fig.Position(3:4);
    try
        for k = 1:n_frame
            G.step_flow(r_dt * (k > 1));
            im = getframe(fig).cdata;
            if size(im, 2) ~= rv_px(1)            % a high-resolution screen: back to the figure size
                im = imresize(im, flip(rv_px));
            end
            if k == 1                             % the box of the drawing in the first frame, with a margin of 8 px
                lv_ink = any(im < 250, 3);
                iv_r = max(find(any(lv_ink, 2), 1) - 8, 1):min(find(any(lv_ink, 2), 1, "last") + 8, size(im, 1));
                iv_c = max(find(any(lv_ink, 1), 1) - 8, 1):min(find(any(lv_ink, 1), 1, "last") + 8, size(im, 2));
            end
            im = im(iv_r, iv_c, :);
            if k == 1
                [im_ind, rm_map] = rgb2ind(im, 255, "nodither");
                imwrite(im_ind, rm_map, s_base + ".gif", LoopCount=Inf, DelayTime=r_dt);
            else
                imwrite(rgb2ind(im, rm_map, "nodither"), rm_map, s_base + ".gif", WriteMode="append", DelayTime=r_dt);
            end
            f_frame(k);
        end
        l_gif = true;
    catch
        if isfile(s_base + ".gif")
            delete(s_base + ".gif");
        end
        exportgraphics(G.ax(1), s_base + ".png", Resolution=150);
        l_gif = false;
    end
end

function s = diagram_caption(G, fig, l_gif, s_label)
    % Caption of a diagram image: what the colors, widths, markers, dots and labels show, from the settings of G
    arguments (Input)
        G                    % The diagram. <@Type> GraphNetDiagram
        fig                  % Its figure. <@Type> matlab.ui.Figure
        l_gif (1,1) logical  % The image is the animated GIF.
        s_label (1,1) string % What the labels show.
    end
    arguments (Output)
        s (1,1) string  % HTML of the caption.
    end
    sct_q = struct("none", "none", "Loss", "the active-power loss Re(S_from + S_to)", "I", "|I|, the current", ...
        "P", "P, the active power", "Q", "Q, the reactive power", "user", "user values", ...
        "V", "|V|, the voltage magnitude", "angle", "∠V, the voltage angle", "G", "G, the series conductance", ...
        "B", "B, the series susceptance", "Y", "|Y|, the magnitude of the series admittance", ...
        "Ysvd", "Ysvd, the largest singular value of the 2&times;2 admittance matrix of the branch", ...
        "S", "|P + jQ|, the apparent power");
    cb = findobj(fig, "Type", "colorbar");
    rv_clim = G.ax(1).CLim;
    s_lim = "";
    if ~isempty(cb)
        s_lim = sprintf(" on the colorbar (turbo), from %.4g (dark blue) to %.4g (dark red); values beyond take the end colors", rv_clim);
    end
    if G.BusColorMode ~= "none"
        s_col = "<b>Color</b>: buses by " + sct_q.(G.BusColorMode) + s_lim + ". The branches, links and components are not colored.";
    elseif G.ColorMode == "none"
        s_col = "<b>Color</b>: none (the components in the colors of their class).";
    else
        s_col = "<b>Color</b>: branches, links and the components on them by " + sct_q.(G.ColorMode) + s_lim + ".";
    end
    s_w = "<b>Branch width</b>: " + sct_q.(G.BranchWidthMode) + sprintf(", mapped onto %g&ndash;%g pt ", G.BranchWidthRange) + ...
        "(the smallest value to the 95th percentile); the links to the components are " + G.LinkWidth + " pt.";
    if G.BranchWidthMode == "none"
        s_w = "<b>Branch width</b>: all the same.";
    end
    s_m = "<b>Markers</b>: squares and bars are buses, the other markers components (circles: generators, triangles: loads)";
    if G.MarkerSizeMode == "none"
        s_m = s_m + ", all of one size.";
    else
        s_m = s_m + ", sized by " + sct_q.(G.MarkerSizeMode) + sprintf(" onto %g&ndash;%g pt.", G.MarkerSizeRange);
    end
    s_f = "<b>Dots</b>: none.";
    if G.FlowMode ~= "none"
        s_f = "<b>White triangles</b>: the direction of the flow of " + sct_q.(G.FlowMode) + ...
            "; their speed is proportional to its size.";
        if ~l_gif
            s_f = s_f + " This is a still image: the frames of the animation could not be captured here.";
        end
    end
    s = join([s_col, s_w, s_m, s_f, "<b>Labels</b>: " + esc(s_label) + ". A click opens the image at full size."], " ");
end

function [tab, sv_grp] = model_equilibrium(net, s_kind, sv_inst, sv_bus, tab_map, tab_comp, tab_br, sm_flow)
    % Equilibrium of all the instances of one model key: one row per instance, columns grouped by kind of variable
    arguments (Input)
        net                     % Network.
        s_kind (1,1) string     % "component", "local", "global" or "branch".
        sv_inst (:,1) string    % Tags of the instances.
        sv_bus (:,1) string     % Bus of each instance ("" for a global controller or a branch).
        tab_map table           % get_variable_map of the network.
        tab_comp table          % Power of the components (Tag, P, Q).
        tab_br table            % Branches (Tag).
        sm_flow (:,6) double    % Flows of the branches (Pfrom, Qfrom, Pto, Qto, Ploss, Qloss).
    end
    arguments (Output)
        tab table               % Tag, then the values.
        sv_grp (1,:) string     % Group of each column (the header above it).
    end
    n = numel(sv_inst);
    tab = table(sv_inst, VariableNames="Tag");
    sv_grp = "";
    sv_head = "Tag";
    if s_kind == "component" || s_kind == "local"
        tab.Bus = sv_bus;
        sv_grp(end+1) = "";
        sv_head(end+1) = "Bus";
    end
    t = tab_map(ismember(tab_map.Owner, sv_inst) & ismember(tab_map.Kind, ["x", "u", "uc", "y", "yc"]), :);
    sv_col = t.Name;
    [~, ~, iv_g] = unique(t.Owner + "|" + t.Kind + "|" + t.Name);
    rv_n = accumarray(iv_g, 1);
    lv_dup = rv_n(iv_g) > 1;                 % a name used twice by one owner: its label without the owner
    sv_col(lv_dup) = erase(t.Label(lv_dup), "_" + t.Owner(lv_dup));
    sct_name = struct("x", "States x", "u", "Inputs u", "uc", "Inputs uc", "y", "Outputs y", "yc", "Outputs yc");
    rm_all = zeros(n, 0);
    for s_k = ["x", "u", "uc", "y", "yc"]
        lv_k = t.Kind == s_k;
        sv_name = unique(sv_col(lv_k), "stable");
        rm = nan(n, numel(sv_name));
        [~, iv_r] = ismember(t.Owner(lv_k), sv_inst);
        [~, iv_c] = ismember(sv_col(lv_k), sv_name);
        rm(sub2ind(size(rm), iv_r, iv_c)) = t.Equilibrium(lv_k);
        rm_all = [rm_all, rm]; %#ok<AGROW>
        sv_head = [sv_head, sv_name']; %#ok<AGROW>
        sv_grp = [sv_grp, repmat(sct_name.(s_k), 1, numel(sv_name))]; %#ok<AGROW>
    end
    if s_kind == "component"
        cv_V = arrayfun(@(s) net.get_element(s).c_Vequilibrium, sv_inst);
        cv_I = arrayfun(@(s) net.get_element(s).c_Iequilibrium, sv_inst);
        [~, iv_c] = ismember(sv_inst, tab_comp.Tag);
        rm_all = [rm_all, abs(cv_V), rad2deg(angle(cv_V)), abs(cv_I), tab_comp.P(iv_c), tab_comp.Q(iv_c)];
        sv_head = [sv_head, "|V|", "∠V", "|I|", "P", "Q"];
        sv_grp = [sv_grp, repmat("Terminal", 1, 5)];
    elseif s_kind == "branch"
        [~, iv_b] = ismember(sv_inst, tab_br.Tag);
        rm_all = [rm_all, sm_flow(iv_b, [1:4, 5])];
        sv_head = [sv_head, "P from", "Q from", "P to", "Q to", "P loss"];
        sv_grp = [sv_grp, repmat("Flow", 1, 5)];
    end
    tab = [tab, array2table(rm_all, VariableNames="v" + (1:size(rm_all, 2)))];
    tab.Properties.VariableDescriptions = cellstr(sv_head);   % the headers shown (html_table)
end

function s = esc(s)
    % Text escaped for HTML (element content and attribute values)
    arguments (Input)
        s string  % Text.
    end
    arguments (Output)
        s string  % Escaped text.
    end
    s = replace(s, ["&", "<", ">", """", "'"], ["&amp;", "&lt;", "&gt;", "&quot;", "&#39;"]);
end

function s = anchor(s)
    % Id of an HTML anchor made from a model key (characters other than letters, digits, - and _ replaced)
    arguments (Input)
        s string  % Model keys.
    end
    arguments (Output)
        s string  % Anchor ids.
    end
    s = regexprep(s, "[^A-Za-z0-9_-]", "_");
end

function tab = param_table(net, s_group, s_class)
    % Parameter group of all buses or branches, without the row names and the Key column
    arguments (Input)
        net                      % Network.
        s_group (1,1) string     % Parameter group.
        s_class (1,1) string     % "Bus" or "Branch".
    end
    arguments (Output)
        tab table                % One row per element.
    end
    tab = net.get_parameter(s_group, Class=s_class);
    if ismember("Key", tab.Properties.VariableNames)
        tab = removevars(tab, "Key");
    end
    tab.Properties.RowNames = {};
end

function s = html_table(tab, opt)
    % Sortable HTML table of a MATLAB table (row names as a first column Tag), with a header row of column groups
    %
    % The headers are the VariableDescriptions when they are all set, else the variable
    % names. NaN is written as a dash. Columns of one group next to each other share one cell
    % of the group row; "" leaves the cell empty.
    arguments (Input)
        tab table                                       % Table to write.
        opt.Fail (:,1) logical = false(height(tab), 1)  % Rows to highlight.
        opt.Group (1,:) string = strings(1, 0)          % Group of each column (none: no group row).
    end
    arguments (Output)
        s (1,1) string  % HTML of the table in a scrolling box.
    end
    sv_name = string(tab.Properties.VariableNames);
    sv_desc = string(tab.Properties.VariableDescriptions);
    if numel(sv_desc) == numel(sv_name) && all(sv_desc ~= "")
        sv_name = sv_desc;
    end
    n = height(tab);
    sm_cell = strings(n, 0);
    sm_val  = strings(n, 0);   % data-v of the numeric cells ("" for text)
    if ~isempty(tab.Properties.RowNames)
        sv_name = ["Tag", sv_name];
        sm_cell = esc(string(tab.Properties.RowNames));
        sm_val  = strings(n, 1);
    end
    for j = 1:width(tab)
        v = tab.(j);
        if isnumeric(v) && isreal(v)
            v = double(v);
            sv = compose("%.6g", v(:,1));
            if size(v, 2) > 1
                sv = arrayfun(@(i) "[" + join(compose("%.6g", v(i,:)), " ") + "]", (1:n)');
            else
                sv(isnan(v)) = "&ndash;";
            end
            sm_val(:, end+1)  = compose("%.17g", v(:,1)); %#ok<AGROW>
            sm_cell(:, end+1) = sv; %#ok<AGROW>
        elseif isnumeric(v)
            sm_val(:, end+1)  = strings(n, 1); %#ok<AGROW>
            sm_cell(:, end+1) = arrayfun(@(i) string(num2str(v(i,:), 6)), (1:n)'); %#ok<AGROW>
        elseif islogical(v)
            sm_val(:, end+1)  = strings(n, 1); %#ok<AGROW>
            sm_cell(:, end+1) = arrayfun(@(i) join(string(v(i,:)), " "), (1:n)'); %#ok<AGROW>
        elseif iscell(v)
            sm_val(:, end+1)  = strings(n, 1); %#ok<AGROW>
            sm_cell(:, end+1) = esc(cellfun(@(c) join(string(c), ", "), v)); %#ok<AGROW>
        else
            sv = string(v);
            sv(ismissing(sv)) = "";
            sm_val(:, end+1)  = strings(n, 1); %#ok<AGROW>
            sm_cell(:, end+1) = esc(join(sv, " ", 2)); %#ok<AGROW>
        end
    end
    lv_num = sm_val ~= "";
    sm_td = "<td>" + sm_cell + "</td>";
    sm_td(lv_num) = "<td class=""num"" data-v=""" + sm_val(lv_num) + """>" + sm_cell(lv_num) + "</td>";
    sv_tr = repmat("<tr>", n, 1);
    sv_tr(opt.Fail) = "<tr class=""fail"">";
    s_head = "<thead>";
    if ~isempty(opt.Group)
        sv_g = [strings(1, numel(sv_name) - numel(opt.Group)), opt.Group];
        iv_start = [1, find(sv_g(2:end) ~= sv_g(1:end-1)) + 1];
        rv_span = diff([iv_start, numel(sv_g) + 1]);
        sv_th = compose('<th colspan="%d">', rv_span');
        lv_g = sv_g(iv_start)' ~= "";
        sv_th(lv_g) = compose('<th colspan="%d" class="g">', rv_span(lv_g)');
        s_head = s_head + "<tr class=""grp"">" + join(sv_th + esc(sv_g(iv_start)') + "</th>", "") + "</tr>";
    end
    s_head = s_head + "<tr class=""col"">" + join("<th>" + esc(sv_name) + "</th>", "") + "</tr></thead>";
    if n == 0
        s_rows = "";
    else
        s_rows = join(sv_tr + join(sm_td, "", 2) + "</tr>", newline);
    end
    s = "<div class=""scroll""><table class=""sortable"">" + s_head + newline + "<tbody>" + newline + ...
        s_rows + newline + "</tbody></table></div>";
end
