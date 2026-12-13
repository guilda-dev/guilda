function update(obj, r_fraction, s_detail)
% Give the measured part of the current stage that is done, and optionally a new detail text.
%
% r_fraction is clipped to [0, 1]; NaN leaves the bar where it is (nothing measured), so
% only the detail text changes. The bar keeps the largest value reached. Cheap enough to
% call at every iteration: the screen is redrawn when the bar moves by a pixel, and for a
% new detail text alone at most every 0.05 s. Before the first set_stage the first stage
% is taken as started.
    arguments (Input)
        obj
        r_fraction (1,1) double   % Part of the current stage that is done, 0 to 1 (NaN: not measured).
        s_detail   (1,1) string = missing  % Detail text (newline for several lines); the last one is kept when omitted.
    end
    if obj.i_stage == 0
        obj.i_stage = 1;
    end
    if ~ismissing(s_detail)
        obj.s_detail = s_detail;
    end
    if ~isnan(r_fraction)
        obj.r_fraction = min(max(r_fraction, 0), 1);
        obj.r_value = max(obj.r_value, sum(obj.rv_weight(1:obj.i_stage-1)) + obj.rv_weight(obj.i_stage)*obj.r_fraction);
    end
    obj.draw(false);
end
