function n_line = count_lines(s_text, r_width, r_char)
% Number of lines of a text wrapped at word boundaries in a width (an estimate on the safe side).
%
% Each newline starts a line; a word longer than the width is cut. A character wider than
% Latin (code above 0x1100: CJK, kana) counts twice r_char.
    arguments (Input)
        s_text  (1,1) string  % Text (newline separates lines).
        r_width (1,1) double  % [px] Width of the text.
        r_char  (1,1) double  % [px] Width of a Latin character (generous).
    end
    arguments (Output)
        n_line (1,1) double  % Number of lines (at least 1).
    end
    n_line = 0;
    r_max  = max(floor(r_width / r_char), 1);   % Latin characters per line
    for s_par = reshape(splitlines(s_text), 1, [])
        n_line = n_line + 1;
        r_used = 0;
        for s_word = reshape(split(s_par, " "), 1, [])
            r_len = sum(1 + (double(char(s_word)) > 4351));
            if r_len == 0
                continue        % a second space
            end
            if r_used > 0 && r_used + 1 + r_len > r_max
                n_line = n_line + 1;   % the word goes to the next line
                r_used = 0;
            elseif r_used > 0
                r_used = r_used + 1;   % the space
            end
            r_used = r_used + r_len;
            n_line = n_line + floor((r_used - 1) / r_max);   % a word longer than the line is cut
            r_used = mod(r_used - 1, r_max) + 1;
        end
    end
    n_line = max(n_line, 1);
end
