function set_stage(obj, k, s_detail)
% Start stage k of the run: the dialog moves to the start of the stage, "disp" prints its line.
%
% "disp" prints "Stage k/n: <name>" and the detail under it (one line per line of
% s_detail); "dialog" passes them to DrawerProgressDialog.set_stage; every mode keeps them
% (i_stage, s_detail).
    arguments (Input)
        obj
        k        (1,1) double {mustBeInteger, mustBePositive}  % Stage to start, 1 to the number of stages.
        s_detail (1,1) string = ""    % Detail text (newline for several lines).
    end
    if k > numel(obj.sv_stage)
        error("GUILDA:ProgressGUILDA:Stage", "%s", msg("GUILDA:ProgressGUILDA:Stage", numel(obj.sv_stage), k));
    end
    obj.i_stage    = k;
    obj.s_detail   = s_detail;
    obj.r_fraction = NaN;
    switch obj.mode
        case "disp"
            fprintf("Stage %d/%d: %s\n", k, numel(obj.sv_stage), obj.sv_stage(k));
            if s_detail ~= ""
                fprintf("  %s\n", replace(s_detail, newline, newline + "  "));
            end
        case "dialog"
            obj.dialog.set_stage(k, s_detail);
    end
end
