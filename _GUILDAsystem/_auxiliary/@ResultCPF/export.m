function s_file = export(obj, filename, opt)
% Write the PV-curve path to a table file.
%
% Writes the path (tab_path: lambda, then V_<bus> and Varg_<bus> of each bus, one row per
% point) to a CSV or Excel file. The format follows the extension of filename (.csv,
% .txt, .xlsx, .xls). A relative filename is relative to the current folder.
% calculate_continuation_powerflow(..., Export=filename) calls it.
%
% Progress (default: ResultProgress of the "Export" settings) shows the progress in a dialog
% ("dialog", true), in the Command Window ("disp") or not ("none", false); the one
% stage Writing the file ends with "file 1 of 1: <name>" (writetable is not measured). The
% dialog closes at the end, also on an error.
    arguments (Input)
        obj
        filename (1,1) string = string(datetime("now","Format","uuMMdd_HHmmss")) + "_CPF.csv"  % Output file; its extension selects the format.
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
            prog.set_stage(1, sprintf("tab_path (%d points) to %s", height(obj.tab_path), s_file));
            writetable(obj.tab_path, s_file);
            prog.update(1, "file 1 of 1: " + s_file);
        otherwise
            error(msg("GUILDA:ResultCPF:ExportFormat", char(s_ext)));
    end
end
