function s_file = export(obj, filename, opt)
% Write the trajectories to a table file or a MAT-file.
%
% Writes the trajectories to a file. The format follows the extension of filename:
% .csv, .txt, .xlsx, .xls write one table (column t, then <bus>_Vreal, <bus>_Vimag,
% <bus>_Ireal, <bus>_Iimag, <bus>_P, <bus>_Q of each bus, <component>_<name> of each
% state and input and <component>_Ireal, <component>_Iimag of the current of each
% component, one column per controller state named by the Label of tab_variable,
% and one column per output named by the Label of tab_output); .mat saves odeResults,
% rm_variable, tab_variable, rm_output, tab_output, options, flag and output, so the
% controller states and outputs (in rm_variable and rm_output only) are kept. A relative filename is
% relative to the current folder.
%
% Progress (default: ResultProgress of the "Export" settings) shows the progress in a dialog
% ("dialog", true), in the Command Window ("disp") or not ("none", false); the stages
% are Building the table (a table file: "bus 12 of 68: <bus>", the columns of each bus and
% its components) and Writing the file (not measured; it ends with "file 1 of 1: <name>"). The
% dialog closes at the end, also on an error.
    arguments (Input)
        obj
        filename (1,1) string = string(datetime("now","Format","uuMMdd_HHmmss")) + "_simulation.csv"  % Output file; its extension selects the format.
        opt.Progress = GUILDA.config("Export", "ResultProgress")  % "dialog", "disp" or "none" (true: "dialog", false: "none").
    end
    arguments (Output)
        s_file  % Path of the written file.
    end
    s_file = filename;
    [~, ~, s_ext] = fileparts(s_file);
    if ~ismember(lower(s_ext), [".csv", ".txt", ".xlsx", ".xls", ".mat"])
        error(msg("GUILDA:ResultODE:ExportFormat", char(s_ext)));
    end
    prog = ProgressGUILDA(opt.Progress, "Export of the result", Stages=["Building the table", "Writing the file"], ...
        Weights=[0.5, 0.5]);
    c_prog = onCleanup(@() delete(prog));

    switch lower(s_ext)
        case {".csv", ".txt", ".xlsx", ".xls"}
            prog.set_stage(1, sprintf("bus 0 of %d", numel(obj.odeResults.Bus)));
            tab = wide_table(obj, prog);
            prog.set_stage(2, sprintf("%d columns, %d rows to %s", width(tab), height(tab), s_file));
            writetable(tab, s_file);
        case ".mat"
            prog.set_stage(2, "odeResults, rm_variable, ... to " + s_file);
            odeResults   = obj.odeResults;
            rm_variable  = obj.rm_variable;
            tab_variable = obj.tab_variable;
            rm_output  = obj.rm_output;
            tab_output = obj.tab_output;
            options    = obj.options;
            flag       = obj.flag;
            output     = obj.output;
            save(s_file, "odeResults", "rm_variable", "tab_variable", "rm_output", "tab_output", ...
                 "options", "flag", "output");
    end
    prog.update(1, "file 1 of 1: " + s_file);
end


function tab = wide_table(obj, prog)
% One column per trajectory, prefixed by the bus or component tag
    arguments (Input)
        obj
        prog  % Progress of the export: one unit per bus. <@Type> ProgressGUILDA
    end
    arguments (Output)
        tab table  % Column t, then the columns of the buses, components, controllers and outputs.
    end
    r   = obj.odeResults;
    tab = table(r.t, 'VariableNames', "t");
    n_bus = numel(r.Bus);
    for i = 1:n_bus
        prog.update((i - 1) / n_bus, sprintf("bus %d of %d: %s", i, n_bus, obj.sv_bus(i)));
        tab = [tab, prefixed([r.Bus(i).V, r.Bus(i).I, r.Bus(i).PQ], obj.sv_bus(i))]; %#ok<AGROW>
        for j = 1:numel(r.Bus(i).Component)
            c = r.Bus(i).Component(j);
            if ~isfield(c, "X")             % a bus without components
                continue
            end
            tab = [tab, prefixed([c.X, c.U, c.I], obj.c_component{i}(j))]; %#ok<AGROW>
        end
    end
    % The Label tells apart controllers with the same tag on different components
    tab_map = obj.tab_variable;
    lv_ctrl = tab_map.Kind == "x" & ~ismember(tab_map.Owner, vertcat(obj.c_component{:}));
    tab = [tab, array2table(obj.rm_variable(:, lv_ctrl), 'VariableNames', tab_map.Label(lv_ctrl))];
    tab = [tab, array2table(obj.rm_output, 'VariableNames', obj.tab_output.Label)];
    prog.update(1, sprintf("bus %d of %d", n_bus, n_bus));
end

function tab = prefixed(tab, s_tag)
    tab.Properties.VariableNames = s_tag + "_" + string(tab.Properties.VariableNames);
end
