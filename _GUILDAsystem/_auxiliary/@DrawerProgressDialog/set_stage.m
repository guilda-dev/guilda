function set_stage(obj, k, s_detail)
% Start stage k: the bar moves to the start of the stage, the text shows its name and s_detail.
%
% The stages before k count as done. A stage that is started again, or an earlier stage,
% does not move the bar back (the bar keeps the largest value reached).
    arguments (Input)
        obj
        k        (1,1) double         % Stage to start, 1 to the number of stages.
        s_detail (1,1) string = ""    % Detail text under the stage line (newline for several lines).
    end
    if k < 1 || k > numel(obj.sv_stage) || k ~= round(k)
        error("GUILDA:DrawerProgressDialog:Stage", "%s", msg("GUILDA:DrawerProgressDialog:Stage", numel(obj.sv_stage), k));
    end
    obj.i_stage    = k;
    obj.r_fraction = 0;
    obj.s_detail   = s_detail;
    obj.r_value    = max(obj.r_value, sum(obj.rv_weight(1:k-1)));
    obj.draw(true);
end
