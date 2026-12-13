function s_file = export(obj, filename, opt)
% Write the bus, connection or branch table to a file.
%
% Writes a table of the result to a CSV (.csv, .txt) or Excel (.xlsx, .xls) file, with
% the row names in the first column and phasors as complex numbers: the bus table
% (tab_bus), or with Table="cub" the connection table (tab_cub), or with Table="branch"
% the branch table (tab_branch). A relative filename is relative to the current folder.
%
% Progress (default: ResultProgress of the "Export" settings) shows the progress in a dialog
% ("dialog", true), in the Command Window ("disp") or not ("none", false); the one
% stage Writing the file ends with "file 1 of 1: <name>" (writetable is not measured). The
% dialog closes at the end, also on an error.
    arguments (Input)
        obj
        filename  (1,1) string = string(datetime("now","Format","uuMMdd_HHmmss")) + "_OPF.csv"  % Output file; its extension selects the format.
        opt.Table (1,1) string {mustBeMember(opt.Table,["bus","cub","branch"])} = "bus"  % Table to write.
        opt.Progress = GUILDA.config("Export", "ResultProgress")  % "dialog", "disp" or "none" (true: "dialog", false: "none").
    end
    arguments (Output)
        s_file  % Path of the written file.
    end
    s_file = filename;
    [~, ~, s_ext] = fileparts(s_file);

    switch lower(s_ext)
        case {".csv", ".txt", ".xlsx", ".xls"}
            prog = ProgressGUILDA(opt.Progress, "Export of the result", Stages="Writing the file");
            c_prog = onCleanup(@() delete(prog));
            prog.set_stage(1, sprintf("tab_%s to %s", opt.Table, s_file));
            tab = obj.("tab_" + opt.Table);
            writetable(tab, s_file, "WriteRowNames", true);
            prog.update(1, "file 1 of 1: " + s_file);
        otherwise
            error(msg("GUILDA:ResultOPF:ExportFormat", char(s_ext)));
    end
end
