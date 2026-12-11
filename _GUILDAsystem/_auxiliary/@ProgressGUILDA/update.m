function stop = update(obj, s_text, r_fraction)
% Show the text of the current step: a line (mode "disp") or the dialog (mode "dialog").
%
% Every mode keeps s_text and r_fraction (the last step). "disp" prints s_text when it
% differs from the last text. "dialog" only keeps them: the timer draws them (draw_dialog),
% so only one caller opens and draws the dialog. stop is always false, so update can be the
% f_iter of a Method class.
    arguments (Input)
        obj
        s_text     (1,1) string         % Text of the current step.
        r_fraction (1,1) double = NaN   % Part done, 0 to 1 (NaN: unknown, the bar moves).
    end
    arguments (Output)
        stop (1,1) logical  % Always false.
    end
    stop = false;
    l_new = s_text ~= obj.s_text;
    obj.s_text     = s_text;      % kept in every mode (the last step)
    obj.r_fraction = r_fraction;
    if obj.mode == "disp" && l_new
        fprintf("  %s\n", s_text);
    end
end
