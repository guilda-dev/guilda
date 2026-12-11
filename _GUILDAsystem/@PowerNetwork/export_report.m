function s_file = export_report(obj, Folder, opt)
% Write an HTML report of the model of the network, to check it in a browser.
%
% Writes one page `<Folder>/index.html` with the figures `diagram.png` and
% `connection.png`, and a copy of KaTeX in `<Folder>/katex` (the files that the reference
% pages use, from `_GUILDAdoc/vendor/katex`), so that the page opens offline, without a
% CDN. The sections, in this order:
%
% 1. Overview: the tag, Hz and baseMVA of the network, the number of buses, branches,
%    components and controllers, the PASS / FAIL counts of `validate`, and the models used
% 2. Network diagram: `plot_diagram` of the equilibrium
% 3. Buses: slack bus, components and the parameters (powerflow, dynamics, operation)
% 4. Branches: end buses and the parameters (dynamics, operation)
% 5. Models: for each model key used in the network (components, local controllers,
%    global controllers, branches), the equations and variables of the help of its class
%    (`GUILDA.disp_equations`) and the dynamics parameters of all its instances
% 6. Equilibrium: bus voltages and injections, the power of the components and the branch
%    flows at the equilibrium of initialize, and every row of `get_variable_map` with its
%    equilibrium value
% 7. Signal connections: `plot_connection`
% 8. Validation: the summary of `validate(false)`; the FAIL rows are highlighted
% 9. Inputs and outputs: `disp_io` of each component and local controller at the
%    equilibrium, one collapsible table per element
%
% The table of contents jumps to the sections, and a click on a column header sorts the
% table by that column. The figures are drawn in invisible figures, which are closed.
%
% The network must be up to date: before net.initialize(), or after an edit that made the
% network, a component or a controller stale, it stops with
% GUILDA:PowerNetwork:ReportStale ("Run net.initialize() first"). An existing Folder is an
% error unless Overwrite=true, which replaces only the files written by the report
% (index.html, the two figures and katex/). The network is not changed.
%
% <@Examples>
% ```matlab
% net = network.Tutorial10bus();
% net.initialize();
% s_file = net.export_report(fullfile(tempdir, "report10"), Overwrite=true);
% web(s_file, "-browser")
% ```
%
% See also PowerNetwork.validate, GUILDA.disp_equations, Component.disp_io, PowerNetwork.plot_diagram, PowerNetwork.plot_connection
%
% <@Group> Queries and checks
    arguments (Input)
        obj
        Folder (1,1) string                    % Folder to write (created; its parent must exist).
        opt.Overwrite (1,1) logical = false    % Replace the report files of an existing folder.
    end
    arguments (Output)
        s_file (1,1) string  % Absolute path of the written index.html.
    end
    simulateFcn_check(obj, "GUILDA:PowerNetwork:ReportStale");

    % Folder
    Folder = strip(Folder, "right", filesep);
    s_parent = fileparts(Folder);
    if s_parent ~= "" && ~isfolder(s_parent)
        error(msg("GUILDA:PowerNetwork:ReportNoParentFolder", Folder));
    end
    if isfolder(Folder)
        if ~opt.Overwrite
            error(msg("GUILDA:PowerNetwork:ReportFolderExists", Folder));
        end
        for s_old = ["index.html", "diagram.png", "connection.png"]
            if isfile(fullfile(Folder, s_old))
                delete(fullfile(Folder, s_old));
            end
        end
        if isfolder(fullfile(Folder, "katex"))
            rmdir(fullfile(Folder, "katex"), "s");
        end
    else
        mkdir(Folder);
    end
    s_root = GUILDA.pwd();
    copyfile(fullfile(s_root, "_GUILDAdoc", "vendor", "katex"), fullfile(Folder, "katex"));

    tab_elem = obj.get_element_table();
    flag     = obj.validate(false);
    tab_val  = flag.summary;
    sv_kind  = ["component", "local", "global", "branch"];
    sv_kindName = ["Components", "Local controllers", "Global controllers", "Branches"];
    c_sec = cell(9, 1);   % HTML of each section

    % 1. Overview
    n_pass = sum(tab_val.Status == "PASS");
    n_fail = sum(tab_val.Status == "FAIL");
    n_nc   = sum(tab_val.Status == "NOT CHECKED");
    sm_card = ["Buses", numel(obj.a_Bus), ""; "Branches", numel(obj.a_Branch), ""];
    for k = 1:3
        sm_card(end+1, :) = [sv_kindName(k), sum(tab_elem.Kind == sv_kind(k)), ""]; %#ok<AGROW>
    end
    sm_card = [sm_card; "PASS", n_pass, "good"; "FAIL", n_fail, "bad"; "NOT CHECKED", n_nc, ""];
    sm_card(sm_card(:,1) == "FAIL" & n_fail == 0, 3) = "good";
    s_cards = join(compose('<div class="card %s"><div class="v">%s</div><div class="k">%s</div></div>', ...
        sm_card(:,3), sm_card(:,2), sm_card(:,1)), newline);
    s_slack = join(string(obj.a_Bus(cellfun(@(b) b.l_isSlack, obj.a_Bus))), ", ");
    tab_net = table(obj.s_tag, obj.tab_parameter.base.Hz, obj.tab_parameter.base.baseMVA, s_slack, ...
        VariableNames=["Network", "Hz", "baseMVA", "Slack bus"]);
    lv_model = ismember(tab_elem.Kind, sv_kind);
    [~, i_kind] = ismember(tab_elem.Kind, sv_kind);
    [~, i_order] = sort(i_kind(lv_model));                 % keys by kind (components first), then in model order
    sv_keyAll = tab_elem.Key(lv_model);
    [sv_key, i_first] = unique(sv_keyAll(i_order), "stable");
    i_first = i_order(i_first);
    sv_cls  = tab_elem.Class(lv_model);
    sv_mk   = tab_elem.Kind(lv_model);
    rv_cnt  = arrayfun(@(s) sum(tab_elem.Key(lv_model) == s), sv_key);
    tab_models = table(sv_key, sv_cls(i_first), sv_mk(i_first), rv_cnt, ...
        VariableNames=["Key", "Class", "Kind", "Count"]);
    c_sec{1} = join([
        "<h1>Model report: " + esc(obj.s_tag) + "</h1>"
        "<p class=""note"">Written by PowerNetwork.export_report on " + esc(string(datetime("now", Format="yyyy-MM-dd HH:mm"))) + ...
            ". Values are per unit on the system base unless a unit is given.</p>"
        "<div class=""cards"">" + s_cards + "</div>"
        html_table(tab_net)
        "<h3>Models used</h3>"
        html_table(tab_models)], newline);

    % 2. Network diagram (plot_diagram of the equilibrium)
    fig = figure(Visible="off", Position=[0 0 1100 800]);
    c_fig = onCleanup(@() delete(fig(isgraphics(fig)))); %#ok<NASGU>   % also on an error
    G = obj.plot_diagram(Parent=fig, State="equilibrium");
    exportgraphics(G.ax(1), fullfile(Folder, "diagram.png"), Resolution=150);
    delete(fig);
    c_sec{2} = "<figure><img src=""diagram.png"" alt=""Network diagram""></figure>" + newline + ...
        "<p class=""note"">PowerNetwork.plot_diagram(State=""equilibrium"").</p>";

    % 3. Buses
    sv_busTag = string(obj.a_Bus);
    sv_busComp = cellfun(@(b) join([strings(1,0), string(b.a_Component(:)')], ", "), obj.a_Bus);
    tab_bus = table(sv_busTag, cellfun(@(b) b.l_isSlack, obj.a_Bus), sv_busComp, ...
        VariableNames=["Tag", "Slack", "Components"]);
    for s_group = ["powerflow", "dynamics", "operation"]
        tab_bus = [tab_bus, param_table(obj, s_group, "Bus")]; %#ok<AGROW>
    end
    c_sec{3} = html_table(tab_bus);

    % 4. Branches
    tab_br = tab_elem(tab_elem.Kind == "branch", ["Tag", "Key", "From", "To"]);
    if height(tab_br) > 0
        for s_group = ["dynamics", "operation"]
            tab_br = [tab_br, param_table(obj, s_group, "Branch")]; %#ok<AGROW>
        end
        tab_br.Properties.RowNames = {};
        c_sec{4} = html_table(tab_br);
    else
        c_sec{4} = "<p class=""note"">The network has no branches.</p>";
    end

    % 5. Models: equations of the help and parameters of all instances, by kind and key
    tab_eq = GUILDA.disp_equations(sv_key);
    sv_html = strings(0,1);
    for k = 1:numel(sv_kind)
        lv_k = tab_models.Kind == sv_kind(k);
        if ~any(lv_k)
            continue
        end
        sv_html(end+1) = "<h3>" + sv_kindName(k) + "</h3><ul>" + ...
            join(compose('<li><a href="#model-%s">%s</a> <code>%s</code></li>', ...
            anchor(tab_models.Key(lv_k)), esc(tab_models.Key(lv_k)), esc(tab_models.Class(lv_k))), "") + "</ul>"; %#ok<AGROW>
        for i = find(lv_k)'
            s_key = tab_models.Key(i);
            sv_inst = tab_elem.Tag(lv_model & tab_elem.Key == s_key);
            sv_html(end+1) = "<h4 id=""model-" + anchor(s_key) + """>" + esc(s_key) + ...
                " <code>" + esc(tab_models.Class(i)) + "</code></h4>" + ...
                "<p class=""note"">Instances (" + numel(sv_inst) + "): " + esc(join(sv_inst, ", ")) + "</p>"; %#ok<AGROW>
            sv_tex = tab_eq.Equations{i};
            if isempty(sv_tex)
                sv_html(end+1) = "<p class=""note"">No equations in the help of this class.</p>"; %#ok<AGROW>
            else
                sv_html(end+1) = join("<div class=""math"" data-tex=""" + esc(sv_tex) + """></div>", newline); %#ok<AGROW>
            end
            if height(tab_eq.Variables{i}) > 0
                sv_html(end+1) = "<p class=""note"">Variables (from the help)</p>" + html_table(tab_eq.Variables{i}); %#ok<AGROW>
            end
            l_param = any(arrayfun(@(s) width(obj.get_element(s).tab_parameter.dynamics) > 0, sv_inst));
            if l_param
                tab_p = obj.get_parameter("dynamics", Key=s_key);
                tab_p = addvars(tab_p, string(tab_p.Properties.RowNames), Before=1, NewVariableNames="Tag");
                tab_p.Properties.RowNames = {};
                sv_html(end+1) = "<p class=""note"">Parameters (tab_parameter.dynamics)</p>" + html_table(tab_p); %#ok<AGROW>
            else
                sv_html(end+1) = "<p class=""note"">No dynamics parameters.</p>"; %#ok<AGROW>
            end
        end
    end
    c_sec{5} = join(sv_html, newline);

    % 6. Equilibrium
    cv_V = obj.cv_Vequilibrium;
    cv_S = cv_V .* conj(obj.cv_Iequilibrium);
    tab_v = table(sv_busTag, abs(cv_V), rad2deg(angle(cv_V)), real(cv_S), imag(cv_S), ...
        VariableNames=["Bus", "|V|", "angle [deg]", "P injection", "Q injection"]);
    tab_comp = tab_elem(tab_elem.Kind == "component", ["Tag", "Key", "Bus"]);
    cv_Sc = arrayfun(@(s) obj.get_element(s).c_Vequilibrium * conj(obj.get_element(s).c_Iequilibrium), tab_comp.Tag);
    tab_comp.P = real(cv_Sc);
    tab_comp.Q = imag(cv_Sc);
    tab_comp.Properties.RowNames = {};
    a_br = obj.a_Branch;
    sm_flow = zeros(numel(a_br), 6);
    for k = 1:numel(a_br)
        rv_S = a_br{k}.cv_Vequilibrium .* conj(a_br{k}.cv_Iequilibrium);
        sm_flow(k, :) = [real(rv_S(1)), imag(rv_S(1)), real(rv_S(2)), imag(rv_S(2)), real(sum(rv_S)), imag(sum(rv_S))];
    end
    tab_flow = [tab_br(:, ["Tag", "From", "To"]), array2table(sm_flow, ...
        VariableNames=["Pfrom", "Qfrom", "Pto", "Qto", "Ploss", "Qloss"])];
    tab_map = obj.get_variable_map();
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
    fig = figure(Visible="off", Position=[0 0 1100 800]);
    c_fig = onCleanup(@() delete(fig(isgraphics(fig)))); %#ok<NASGU>
    G = obj.plot_connection(Parent=fig);
    ax = G.ax(1);
    fig.Position = [0 0 max(40 * diff(ax.XLim), 900), max(40 * diff(ax.YLim) + 90, 400)];
    exportgraphics(ax, fullfile(Folder, "connection.png"), Resolution=150);
    delete(fig);
    c_sec{7} = "<figure><img src=""connection.png"" alt=""Signal connections""></figure>" + newline + ...
        "<p class=""note"">PowerNetwork.plot_connection(): local (blue), global (orange) and observe (green, dashed) signals.</p>";

    % 8. Validation
    c_sec{8} = sprintf("<p class=""note"">PowerNetwork.validate(false): %d PASS, %d FAIL, %d NOT CHECKED.</p>", ...
        n_pass, n_fail, n_nc) + newline + html_table(tab_val, tab_val.Status == "FAIL");

    % 9. Inputs and outputs of each component and local controller
    sv_html = "<div class=""tools""><button data-toggle=""open"" data-target=""io"">Expand all</button>" + ...
        "<button data-toggle=""close"" data-target=""io"">Collapse all</button></div>";
    for k = find(tab_val.Kind ~= "GlobalController")'
        s_tag = tab_val.Tag(k);
        s_cls = "";
        if tab_val.Status(k) == "FAIL"
            s_cls = " class=""fail""";
        end
        sv_html(end+1) = "<details><summary" + s_cls + ">" + esc(s_tag) + "<span class=""cls"">" + ...
            esc(tab_val.Class(k)) + "</span></summary>" + html_table(obj.get_element(s_tag).disp_io()) + "</details>"; %#ok<AGROW>
    end
    c_sec{9} = join(sv_html, newline);

    % Page
    sv_id    = ["overview", "diagram", "buses", "branches", "models", "equilibrium", "connection", "validation", "io"];
    sv_title = ["Overview", "Network diagram", "Buses", "Branches", "Models", "Equilibrium", ...
                "Signal connections", "Validation", "Inputs and outputs"];
    s_toc  = "<ol>" + join(compose('<li><a href="#%s">%s</a></li>', sv_id', sv_title'), "") + "</ol>";
    sv_body = strings(9, 1);
    for k = 1:9
        s_head = "<h2>" + sv_title(k) + "</h2>";
        if k == 1
            s_head = "";
        end
        sv_body(k) = "<section id=""" + sv_id(k) + """>" + s_head + newline + c_sec{k} + newline + "</section>";
    end
    s_page = fileread(fullfile(s_root, "_GUILDAsystem", "resources", "report", "template.html"));
    s_page = replace(string(s_page), ["{{TITLE}}", "{{TOC}}", "{{BODY}}"], ...
        ["Model report: " + esc(obj.s_tag), s_toc, join(sv_body, newline)]);
    s_file = string(fullfile(Folder, "index.html"));
    writelines(s_page, s_file, Encoding="UTF-8");
    s_file = string(java.io.File(s_file).getCanonicalPath());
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

function s = html_table(tab, lv_fail)
    % Sortable HTML table of a MATLAB table (row names as a first column Tag); rows of lv_fail highlighted
    arguments (Input)
        tab table                                   % Table to write.
        lv_fail (:,1) logical = false(height(tab), 1)  % Rows to highlight.
    end
    arguments (Output)
        s (1,1) string  % HTML of the table in a scrolling box.
    end
    sv_name = string(tab.Properties.VariableNames);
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
    sv_tr(lv_fail) = "<tr class=""fail"">";
    s_head = "<thead><tr>" + join("<th>" + esc(sv_name) + "</th>", "") + "</tr></thead>";
    if n == 0
        s_rows = "";
    else
        s_rows = join(sv_tr + join(sm_td, "", 2) + "</tr>", newline);
    end
    s = "<div class=""scroll""><table class=""sortable"">" + s_head + newline + "<tbody>" + newline + ...
        s_rows + newline + "</tbody></table></div>";
end
