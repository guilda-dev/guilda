function draw_dialog(obj)
% Open or redraw the dialog with the last text of update (timer callback of mode "dialog").
%
% Only the timer draws the dialog. A timer callback can interrupt the analysis between
% any two statements, so when update also opened the dialog, the timer could open a second
% one between its check and its waitbar call; the handle of one was lost and that dialog
% stayed open after delete. The timer does not interrupt itself (it waits for the callback
% to end), so the dialog opens once. A callback that runs after delete stopped the timer
% draws nothing. A dialog closed by the user is not opened again.
    arguments (Input)
        obj
    end
    if ~isvalid(obj.h_timer) || obj.h_timer.Running == "off"
        return          % stopped by delete
    end
    l_open = ~isempty(obj.dialog) && isvalid(obj.dialog);
    if ~isempty(obj.dialog) && ~l_open
        return          % closed by the user
    end
    obj.n_draw = obj.n_draw + 1;
    r_bar = obj.r_fraction;
    if isnan(r_bar)
        r_bar = mod(obj.n_draw, 20)/20;   % unknown: a moving bar
    end
    r_bar = min(max(r_bar, 0), 1);
    if ~l_open
        h_app = findall(groot, "Type", "figure", "Tag", "GUILDA:app", "Visible", "on");
        if isempty(h_app)
            obj.dialog = waitbar(r_bar, obj.s_text, "Name", obj.s_title);
        else
            obj.dialog = uiprogressdlg(h_app(1), "Title", obj.s_title, "Message", obj.s_text, ...
                "Indeterminate", isnan(obj.r_fraction), "Value", r_bar);
        end
    elseif isa(obj.dialog, "matlab.ui.dialog.ProgressDialog")
        obj.dialog.Message = obj.s_text;
        obj.dialog.Indeterminate = isnan(obj.r_fraction);
        obj.dialog.Value = r_bar;
    else
        waitbar(r_bar, obj.dialog, obj.s_text);
    end
    drawnow limitrate
end
