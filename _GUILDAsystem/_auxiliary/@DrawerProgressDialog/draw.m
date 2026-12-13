function draw(obj, l_now)
% Show the state on the screen: the text, the height that fits it, the bar and its percentage.
%
% Without l_now the dialog is drawn when the fill of the bar moves by a pixel, otherwise
% not within 0.05 s of the last drawing: the bar is never behind the value, and update at
% every iteration stays cheap (the fill moves at most its width in pixels in a run). The height only grows, keeping the top of the dialog in place.
    arguments (Input)
        obj
        l_now (1,1) logical  % Draw now (a new stage, the opening), whatever the time since the last drawing.
    end
    if isempty(obj.h_container) || ~isvalid(obj.h_container)
        return          % nothing drawn (-batch), or closed by the user
    end
    sct_h = obj.sct_h;
    rv_track = sct_h.track.Position;
    r_w = round(obj.r_value * rv_track(3));      % [px] width of the fill
    if ~l_now && r_w == obj.r_wDrawn && ~isempty(obj.r_drawn) && toc(obj.r_drawn) < 0.05
        return          % the bar would not move: the text waits (at most 0.05 s)
    end
    obj.r_drawn = tic;
    obj.r_wDrawn = r_w;
    s_stage = "";
    if obj.i_stage > 0
        s_stage = "Stage " + obj.i_stage + "/" + numel(obj.sv_stage) + ": " + obj.sv_stage(obj.i_stage);
    end
    if string(sct_h.stage.Text) ~= s_stage
        sct_h.stage.Text = s_stage;
    end
    if string(sct_h.detail.Text) ~= obj.s_detail
        sct_h.detail.Text = obj.s_detail;
    end

    % Height that fits the wrapped text (estimated generously: a label cannot be measured)
    r_pad   = 14;
    r_inner = obj.r_width - 2*r_pad;
    r_hStage  = 18 * count_lines(s_stage, r_inner, 8.5);
    r_hDetail = 16 * count_lines(obj.s_detail, r_inner, 7.5) * (obj.s_detail ~= "");
    r_title = 0;
    if isa(obj.h_container, "matlab.ui.container.Panel")
        r_title = 22;   % title bar of the panel
    end
    r_need = r_pad + 12 + 12 + r_hDetail + 6 + r_hStage + r_pad + r_title;
    if r_need > obj.r_height
        rv_pos = obj.h_container.Position;
        rv_pos(2) = rv_pos(2) + rv_pos(4) - r_need;   % the top stays in place
        rv_pos(4) = r_need;
        obj.h_container.Position = rv_pos;
        obj.r_height = r_need;
        r_y = r_pad + 12 + 12;
        sct_h.detail.Position = [r_pad, r_y, r_inner, max(r_hDetail, 1)];
        sct_h.stage.Position  = [r_pad, r_y + r_hDetail + 6, r_inner, r_hStage];
    end

    % Bar: the fill over the track, and the percentage (floor: 100 % only when done)
    if r_w >= 1
        sct_h.fill.Position = [rv_track(1), rv_track(2), r_w, rv_track(4)];
        sct_h.fill.Visible = "on";
    end
    sct_h.percent.Text = floor(100*obj.r_value + 1e-9) + " %";
    drawnow limitrate
end
