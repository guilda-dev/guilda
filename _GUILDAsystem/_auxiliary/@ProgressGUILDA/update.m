function stop = update(obj, value, s_detail)
% Give the measured part of the current stage and a detail text: the dialog, a line, or nothing.
%
%   prog.update(r_fraction, s_detail)   measured part 0 to 1 (NaN: not measured), detail (kept when omitted)
%   prog.update(s_text, r_fraction)     older form: the text is the detail, r_fraction NaN when omitted
%
% Every mode keeps the detail and the fraction (s_detail, r_fraction). "disp" prints the
% detail when it differs from the last one; "dialog" passes them to the DrawerProgressDialog
% (cheap: update can be called at every iteration). Before the
% first set_stage the first stage is taken as started. stop is always false, so update can
% be the f_iter of a Method class.
    arguments (Input)
        obj
        value          % Measured part of the current stage, 0 to 1 (NaN: not measured); in the older form, the detail text.
        s_detail = missing  % Detail text (newline for several lines; kept when omitted); in the older form, the fraction.
    end
    arguments (Output)
        stop (1,1) logical  % Always false.
    end
    stop = false;
    if isnumeric(value)
        r_fraction = double(value);
        s_detail   = string(s_detail);
    else                                  % older form update(s_text, r_fraction)
        r_fraction = NaN;
        if ~ismissing(s_detail)
            r_fraction = double(s_detail);
        end
        s_detail = string(value);
    end
    if obj.i_stage == 0
        obj.i_stage = 1;
    end
    l_new = ~ismissing(s_detail) && s_detail ~= obj.s_detail;
    if l_new
        obj.s_detail = s_detail;
    end
    if ~isnan(r_fraction)
        obj.r_fraction = r_fraction;
    end
    switch obj.mode
        case "disp"
            if l_new
                fprintf("  %s\n", replace(s_detail, newline, newline + "  "));
            end
        case "dialog"
            obj.dialog.update(r_fraction, s_detail);
    end
end
