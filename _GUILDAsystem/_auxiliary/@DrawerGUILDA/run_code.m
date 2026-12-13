function [l_ok, s_detail] = run_code(obj, s_group, s_label, s_code, opt)
% Run code through the history, with a progress dialog for a long run; a failure shows an alert.
%
% With Progress, a DrawerProgressDialog in the app window (only on a visible figure outside
% matlab -batch) shows the two stages of the run: Running the code (the message and the
% code; not measured, so the bar stays at the start) and Updating the app (on_history_changed
% starts it when the run ended, before the app draws the result, e.g. the main layout after
% the start screen). It closes when the run and the update end, also on an error. A failed
% run shows its message in a uialert on a visible figure; the log keeps it in any case.
    arguments (Input)
        obj
        s_group (1,1) string           % Group of the entry (a section of the script).
        s_label (1,1) string           % Label of the entry.
        s_code  (1,1) string           % MATLAB code to run.
        opt.Progress (1,1) string = "" % Message of the first stage of the progress dialog ("": no dialog).
    end
    arguments (Output)
        l_ok     (1,1) logical  % True when the code ran without an error.
        s_detail (1,1) string   % Result summary or error message (HistoryGUILDA.run).
    end
    l_visible = isvalid(obj.h_figure) && obj.h_figure.Visible && ~batchStartupOptionUsed;
    if opt.Progress ~= "" && l_visible
        dlg = DrawerProgressDialog(s_label, ["Running the code", "Updating the app"], Weights=[0.7, 0.3]);
        c_progress = onCleanup(@() delete(dlg));    % also on an error
        obj.progress = dlg;
        dlg.set_stage(1, opt.Progress + newline + s_code);
    end
    [l_ok, s_detail] = obj.history.run(s_group, s_label, s_code);
    obj.progress = [];
    clear c_progress    % the dialog closes before an alert
    if ~l_ok && l_visible
        uialert(obj.h_figure, regexprep(s_detail, " \(\d+\.\d+ s\)$", ""), s_label);
    end
end
