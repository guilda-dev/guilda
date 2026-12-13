function path = export(obj, path, opt)
% Write the network and its scenarios to a model folder.
%
% Writes the network to a model folder that PowerNetwork.import reads back:
%   <path>/network/parameter.csv        Hz, baseMVA (net.tab_parameter.base)
%   <path>/bus/parameter.csv            one row per bus, in the order of net.a_Bus
%   <path>/branch/parameter.csv         one row per branch; From/To are bus row numbers
%   <path>/component/<key>/main.csv     one row per component of type <key>
%   <path>/component/<key>/dynamics.csv distinct parameter rows (column ParameterID)
%   <path>/component/<key>/opf.csv      distinct OPF rows (column OpfID)
%   <path>/local_controller/<key>/parameter.csv   one row per local controller of type <key>
%   <path>/local_controller/<key>/option.json     constructor arguments outside the table
%                                       (get_option, e.g. Q and R of an LQR), by FullTag
%   <path>/global_controller/<key>/parameter.csv  one row per controlled component of each
%                                       global controller of type <key> (none without them)
%   <path>/scenario/<tag>.json          one file per scenario of net.a_Scenario (none
%                                       without scenarios)
% The bus column Slack is 1 for the slack bus. The column FullTag of the bus, branch and
% component tables holds the full tag; the bus column Tag holds its prefix (the tag
% without its trailing digits). A scenario file holds Format ("GUILDAscenario"), version,
% Description, Time, and Event, Offset and Input: one object per row of tab_event, tab_offset
% and tab_input with the column names as fields (version 2), empty ones left out;
% a time-series InputValue is an object with Time and Value (one array per point).
% Every local controller is written, the default Static AVR and governor included, so
% local_controller/ (made also when there are none) is the full set of local controllers
% of the network. Its columns are Component (full tag of the component, also for a PSS),
% FullTag (full tag of the controller) and the columns of its dynamics table. A global
% controller has one row per controlled component, in their order: FullTag (the same on
% each row), Component and the columns of its dynamics table. Equilibria and the values
% that initialize computes (e.g. the gain of an LQR) are not saved.
% When the folder name starts with "@" (e.g. "@MyNet"), a class file MyNet.m is also
% written, so that the folder is a network class (net = MyNet()) when its parent folder
% is on the MATLAB path.
% An existing folder is an error unless Overwrite=true, which first deletes the network,
% bus, branch, component, local_controller, global_controller and scenario subfolders and
% the class file written by an earlier export.
%
% Progress (default: NetworkProgress of the "Export" settings) shows the progress in a
% dialog ("dialog", true), in the Command Window ("disp") or not ("none", false), in two
% stages: Preparing (the old subfolders deleted, the controllers collected; not measured)
% and Writing files, where the bar follows the files written, one unit per table or model
% key ("file 3 of 9: component/gen-classical"; a key counts once for its main, dynamics and
% opf files). The dialog closes at the end, also on an error.
%
% <@Examples>
% ```matlab
% net  = network.IEEE14bus;
% path = net.export(fullfile(tempdir, "@MyIEEE14"), Overwrite=true);
% net2 = PowerNetwork.import(path);
% ```
%
% See also PowerNetwork.import
%
% <@Group> Data IO

    arguments (Input)
        obj
        path            (1,1) string           % Model folder to write (created; its parent must exist).
        opt.Overwrite   (1,1) logical = false  % Replace an existing folder.
        opt.ClassFile   (1,1) logical          % Write the class file <name>.m (name = folder name without the leading @). Default: true when the folder name starts with @.
        opt.Progress {mustBeProgress} = GUILDA.config("Export", "NetworkProgress")  % "dialog", "disp" or "none" (true: "dialog", false: "none").
    end
    arguments (Output)
        path  % The written model folder.
    end
    path = strip(path, "right", filesep);
    [s_parent, s_folder] = fileparts(path);
    if ~isfield(opt, "ClassFile")
        opt.ClassFile = startsWith(s_folder, "@");
    end
    s_class = strip(s_folder, "left", "@");
    if opt.ClassFile && ~isvarname(s_class)
        error(msg("GUILDA:export:InvalidClassName", s_class));
    end
    if s_parent ~= "" && ~isfolder(s_parent)
        error(msg("GUILDA:export:NoParentFolder", s_parent));
    end
    if isfolder(path) && ~opt.Overwrite
        error(msg("GUILDA:export:FolderExists", path));
    end
    prog = ProgressGUILDA(opt.Progress, "Export of the network", Stages=["Preparing", "Writing files"], ...
        Weights=[0.1, 0.9]);
    c_prog = onCleanup(@() delete(prog));
    prog.set_stage(1, "Model folder " + path);
    if isfolder(path)
        for s_sub = ["network", "bus", "branch", "component", "local_controller", "global_controller", "scenario"]
            if isfolder(fullfile(path, s_sub))
                rmdir(fullfile(path, s_sub), "s");
            end
        end
        if isfile(fullfile(path, s_class + ".m"))
            delete(fullfile(path, s_class + ".m"));
        end
    end
    for s_sub = ["network", "bus", "branch", "component", "local_controller"]
        mkdir(fullfile(path, s_sub));
    end

    % The controllers: local ones of the components in order (the controllers of each depth
    % first), global ones with their controlled components
    a_Comp  = tools.vcellfun(@(bus) bus.a_Component, obj.a_Bus);
    c_Con     = cell(0,1);
    c_ConComp = cell(0,1);
    for i_comp = 1:numel(a_Comp)
        a_Coni    = all_controllers(a_Comp{i_comp});
        c_Con     = [c_Con; a_Coni]; %#ok<AGROW>
        c_ConComp = [c_ConComp; repmat({string(a_Comp{i_comp})}, numel(a_Coni), 1)]; %#ok<AGROW>
    end
    c_Unit = cellfun(@(con) string(cellfun(@(u) string(u), con.controlledUnits, 'UniformOutput', false)), ...
                     obj.a_GlobalController, 'UniformOutput', false);

    % Files: network, bus, branch, one per component key, local and global controller key,
    % scenario, and the class file
    sv_key  = tools.vcellfun(@(comp) string(comp.key), a_Comp);
    [sv_key,~,i_keymap] = unique(sv_key);
    n_file  = 3 + numel(sv_key) + numel(unique(string(cellfun(@(c) c.key, c_Con, 'UniformOutput', false)))) + ...
        numel(unique(string(cellfun(@(c) c.key, obj.a_GlobalController, 'UniformOutput', false)))) + numel(obj.a_Scenario) + opt.ClassFile;
    f_done  = @(i_file, s_name) prog.update(i_file / n_file, sprintf("file %d of %d: %s", i_file, n_file, s_name));
    prog.set_stage(2, sprintf("file 0 of %d", n_file));

    % Export network base values
    writetable(obj.a_Parameter{cellfun(@(p) p.s_tag=="base", obj.a_Parameter)}.tab_parameter, fullfile(path, "network", "parameter.csv"));
    f_done(1, "network/parameter.csv");

    % Export bus and branch data
    sv_bus = string(obj.a_Bus);
    writetable(bus_table(obj),             fullfile(path, "bus",    "parameter.csv"));
    f_done(2, "bus/parameter.csv");
    writetable(branch_table(obj, sv_bus), fullfile(path, "branch", "parameter.csv"));
    f_done(3, "branch/parameter.csv");
    i_file = 3;

    % Export component data
    for i_key = 1:numel(sv_key)
        s_path_comp   = fullfile(path, "component", sv_key(i_key));
        a_Compi       = a_Comp(i_keymap == i_key);
        mkdir(s_path_comp);

        [tab_para, tab_dyn, tab_opf] = component_table(a_Compi, sv_bus);
        writetable(tab_para, fullfile(s_path_comp, "main.csv"));
        writetable(tab_dyn,  fullfile(s_path_comp, "dynamics.csv"));
        writetable(tab_opf,  fullfile(s_path_comp, "opf.csv"));
        i_file = i_file + 1;
        f_done(i_file, "component/" + sv_key(i_key));
    end

    % Export local controllers
    i_file = write_controllers(c_Con, c_ConComp, fullfile(path, "local_controller"), false, i_file, f_done);

    % Export global controllers (one row per controlled component)
    if ~isempty(obj.a_GlobalController)
        mkdir(fullfile(path, "global_controller"));
        i_file = write_controllers(obj.a_GlobalController, c_Unit, fullfile(path, "global_controller"), true, i_file, f_done);
    end

    i_file = write_scenarios(obj, path, i_file, f_done);

    % Class file
    if opt.ClassFile
        writelines(class_file(s_class, obj), fullfile(path, s_class + ".m"));
        f_done(i_file + 1, s_class + ".m");
    end

end


function i_file = write_controllers(c_Con, c_Comp, s_dir, l_global, i_file, f_done)
    % <s_dir>/<key>/parameter.csv for the controllers c_Con; c_Comp{k} holds the full tags of
    % the component of c_Con{k} (local) or of its controlled components (global).
    % <s_dir>/<key>/option.json: get_option of the controllers of the key, by FullTag, when
    % one of them has a value (a complex value is written as {"re": ..., "im": ...}).
    % Each key is one file of the progress: f_done(i_file, "<folder>/<key>").
    arguments (Input)
        c_Con  (:,1) cell      % Controllers.
        c_Comp (:,1) cell      % Full tags of the component (local) or controlled components (global) of each.
        s_dir  (1,1) string    % local_controller or global_controller folder of the model folder.
        l_global (1,1) logical % Global controllers (FullTag before Component).
        i_file (1,1) double    % Number of the files written before.
        f_done                 % Called as f_done(i_file, s_name) when a key is written. <@Type> function_handle
    end
    arguments (Output)
        i_file (1,1) double    % Number of the files written, these included.
    end
    sv_key = strings(numel(c_Con), 1);
    for k = 1:numel(c_Con)
        sv_key(k) = c_Con{k}.key;
    end
    for s_key = unique(sv_key).'
        iv_con = find(sv_key == s_key).';
        c_tab  = cell(numel(iv_con), 1);
        sct_option = struct();
        for k = 1:numel(iv_con)
            con       = c_Con{iv_con(k)};
            sct = con.get_option();
            for s_name = string(fieldnames(sct)).'
                if isnumeric(sct.(s_name)) && ~isreal(sct.(s_name))
                    sct.(s_name) = struct("re", real(sct.(s_name)), "im", imag(sct.(s_name)));
                end
            end
            if ~isempty(fieldnames(sct))
                sct_option.(string(con)) = sct;
            end
            tab_dyn   = con.tab_parameter.dynamics;
            tab_dyn.Properties.RowNames = {};       % a global controller: the Component column
            Component = c_Comp{iv_con(k)}(:);
            FullTag   = repmat(string(con), height(tab_dyn), 1);
            if l_global
                c_tab{k} = [table(FullTag, Component), tab_dyn];
            else
                c_tab{k} = [table(Component, FullTag), tab_dyn];
            end
        end
        mkdir(fullfile(s_dir, s_key));
        writetable(vertcat(c_tab{:}), fullfile(s_dir, s_key, "parameter.csv"));
        if ~isempty(fieldnames(sct_option))
            writelines(jsonencode(sct_option, PrettyPrint=true, ConvertInfAndNaN=false), fullfile(s_dir, s_key, "option.json"));
        end
        i_file = i_file + 1;
        [~, s_folder] = fileparts(s_dir);
        f_done(i_file, s_folder + "/" + s_key);
    end
end

function tab_pf = bus_table(net)
    n_bus = numel(net.a_Bus);
    Tag   = strings(n_bus,1);
    FullTag = strings(n_bus,1);
    Slack = zeros(n_bus,1);
    for i = 1:n_bus
        FullTag(i) = string(net.a_Bus{i}.s_tag);
        Tag(i)   = regexprep(FullTag(i), '\d+$', '');
        Slack(i) = net.a_Bus{i}.l_isSlack;
    end

    get_tab = @(b) [b.a_Parameter{cellfun(@(p) p.s_tag=="powerflow", b.a_Parameter)}.tab_parameter,...
                    b.a_Parameter{cellfun(@(p) p.s_tag=="operation", b.a_Parameter)}.tab_parameter,...
                    b.a_Parameter{cellfun(@(p) p.s_tag=="dynamics", b.a_Parameter)}.tab_parameter,...
                    b.a_Parameter{cellfun(@(p) p.s_tag=="graph", b.a_Parameter)}.tab_parameter];
    tab_bus = tools.vcellfun(@(b) get_tab(b), net.a_Bus);
    tab_pf  = [table(Tag, FullTag), tab_bus, table(Slack)];
end

function tab_para = branch_table(net, sv_bus)
    n_bra = numel(net.a_Branch);
    Type  = strings(n_bra,1);
    From  = nan(n_bra,1);
    To    = nan(n_bra,1);
    FullTag = strings(n_bra,1);
    for i = 1:n_bra
        br = net.a_Branch{i};
        FullTag(i) = string(br);
        Type(i) = br.key;
        From(i) = find(sv_bus == string(br.a_Bus{1}));
        To(i)   = find(sv_bus == string(br.a_Bus{2}));
    end

    get_tab = @(b) [b.a_Parameter{cellfun(@(p) p.s_tag=="dynamics", b.a_Parameter)}.tab_parameter,...
                    b.a_Parameter{cellfun(@(p) p.s_tag=="operation", b.a_Parameter)}.tab_parameter,...
                    b.a_Parameter{cellfun(@(p) p.s_tag=="graph", b.a_Parameter)}.tab_parameter];
    tab_bra  = tools.vcellfun(@(b) get_tab(b), net.a_Branch);
    tab_para = [table(Type, From, To, FullTag), tab_bra];
end

function [tab_opt, tab_para, tab_opf] = component_table(a_Comp, sv_Bus)
    n_comp = numel(a_Comp);

    Bus = nan(n_comp,1);
    FullTag = strings(n_comp,1);
    OPFinit_P0 = nan(n_comp,1);
    OPFinit_Q0 = nan(n_comp,1);
    OPFcost_HP = nan(n_comp,1);
    OPFcost_HQ = nan(n_comp,1);
    OPFcost_fP = nan(n_comp,1);
    OPFcost_fQ = nan(n_comp,1);
    OPFcost_c  = nan(n_comp,1);
    OPFcost_startup  = nan(n_comp,1);
    OPFcost_shutdown = nan(n_comp,1);

    para = cell(n_comp,1);

    for i = 1:n_comp
        comp = a_Comp{i};
        para{i} = comp.a_Parameter{cellfun(@(p) p.s_tag=="dynamics", comp.a_Parameter)}.tab_parameter;

        tab_OPF  = comp.a_Parameter{cellfun(@(p) p.s_tag=="OPF", comp.a_Parameter)}.tab_parameter;
        Bus(i) = find(sv_Bus == string(comp.a_Bus));
        FullTag(i) = string(comp);
        OPFinit_P0(i) = tab_OPF.P0;
        OPFinit_Q0(i) = tab_OPF.Q0;
        OPFcost_HP(i) = tab_OPF.HP;
        OPFcost_HQ(i) = tab_OPF.HQ;
        OPFcost_fP(i) = tab_OPF.fP;
        OPFcost_fQ(i) = tab_OPF.fQ;
        OPFcost_c(i)  = tab_OPF.c;
        OPFcost_startup(i)  = tab_OPF.startup;
        OPFcost_shutdown(i) = tab_OPF.shutdown;
    end

    tab_opf   = table(OPFinit_P0, OPFinit_Q0, OPFcost_HP, OPFcost_HQ, OPFcost_fP, OPFcost_fQ, OPFcost_c, OPFcost_startup, OPFcost_shutdown);
    tab_para  = vertcat(para{:});

    [tab_opf,  ~, OpfID]       = unique(tab_opf, 'rows', 'stable');
    [tab_para, ~, ParameterID] = unique(tab_para,'rows', 'stable');


    get_tab = @(b) [b.a_Parameter{cellfun(@(p) p.s_tag=="powerflow", b.a_Parameter)}.tab_parameter,...
                    b.a_Parameter{cellfun(@(p) p.s_tag=="operation", b.a_Parameter)}.tab_parameter,...
                    b.a_Parameter{cellfun(@(p) p.s_tag=="graph", b.a_Parameter)}.tab_parameter];
    tab_comp  = tools.vcellfun(@(c) get_tab(c), a_Comp);
    tab_opt   = [table(Bus, FullTag), tab_comp, table(ParameterID,OpfID)];

    OpfID    = (1:size(tab_opf,1))';
    tab_opf  = [table(OpfID), tab_opf];

    ParameterID = (1:size(tab_para,1))';
    tab_para    = [table(ParameterID), tab_para];
end

function s_code = class_file(s_class, net)
    s_template   = fullfile(fileparts(mfilename("fullpath")), "private", "export_class.txt");
    s_code       = string(fileread(s_template));

    a_comp   = tools.vcellfun(@(bus) bus.a_Component, net.a_Bus);
    l_isgen  = tools.vcellfun(@(comp) isa(comp, "component.generator.abstract"), a_comp);
    l_isload = tools.vcellfun(@(comp) isa(comp, "component.load.abstract") || isa(comp, "component.motor.abstract"), a_comp);
    l_others = ~(l_isgen|l_isload);

    n_count = [numel(net.a_Bus), numel(net.a_Branch), numel(a_comp), ...
               sum(l_isgen), sum(l_isload), sum(l_others)];

    sr_rep = ["___MODEL_NAME___"     , ...
               "____MADE_DATE____"    , ...
               "___BUS_NUM___"        , ...
               "___BRANCH_NUM___"     , ...
               "___COMPONENT_NUM___"  , ...
               "___GENERATOR_NUM___"  , ...
               "___LOAD_NUM___"       , ...
               "___COMPENSATOR_NUM___"];
    sr_new = [s_class, ...
               string(datetime("now","Format","uuuu/MM/dd HH:mm:ss")), ...
               string(n_count)];
    s_code = replace(s_code, sr_rep, sr_new);
end
