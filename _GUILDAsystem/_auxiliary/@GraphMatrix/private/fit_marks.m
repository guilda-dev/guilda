function fit_marks(G)
% Fit the markers and the value texts of a GraphMatrix to the size of its cells on the screen.
%
% The size of a cell is taken from the plot box of the axes (its pixel position reduced to
% PlotBoxAspectRatio) divided by the number of columns and rows, in points. A circle
% ("circle") is 75 % of the smaller side of a cell, so no circle reaches the next one; a
% dot ("dot", whose disc is about a third of MarkerSize) keeps its size from the size of
% the matrix and is made smaller when it would not fit its cell. The value texts are bold,
% at least the font size of the axes when they fit their cell (smaller when not, larger
% for large cells), white on a dark background (the red circle, a dark color of the image)
% and black on a light one. Called when the scene is drawn and when the figure is resized.
    arguments (Input)
        G   % Graph whose marks are fitted (GraphMatrix); nothing for a deleted one.
    end
    if isempty(G) || ~isvalid(G) || isempty(G.sct_plt) || ~isgraphics(G.ax(1))
        return
    end
    ax  = G.ax(1);
    d   = G.sct_data;
    plt = G.sct_plt;
    n_row = max(numel(d.sv_rowName), 1);
    n_col = max(numel(d.sv_colName), 1);
    try
        rv_px = getpixelposition(ax);
    catch
        rv_px = [0 0 400 400];
    end
    r_ratio = ax.PlotBoxAspectRatio(1) / ax.PlotBoxAspectRatio(2);
    r_w = rv_px(3);
    r_h = rv_px(4);
    if r_w / max(r_h, 1) > r_ratio      % the plot box fills the height
        r_w = r_h * r_ratio;
    else                                % or the width
        r_h = r_w / r_ratio;
    end
    r_ptPerPx = 72 / get(groot, "ScreenPixelsPerInch");
    r_cellW = max(r_w / n_col, 1) * r_ptPerPx;    % [pt]
    r_cellH = max(r_h / n_row, 1) * r_ptPerPx;    % [pt]
    r_cell  = min(r_cellW, r_cellH);

    if d.s_pattern == "circle"
        r_size = max(1, 0.75 * r_cell);
        set([plt.Pattern, plt.Zero], "MarkerSize", r_size);
    else
        r_size = max(4, min(15, 1500 / max([n_row, n_col, 1])));
        set(plt.Pattern, "MarkerSize", max(1, min(r_size, 2.4 * r_cell)));
    end

    h_text = plt.Text(isgraphics(plt.Text));
    if isempty(h_text)
        return
    end
    n_char = max(strlength(string({h_text.String})));
    r_fit  = min(0.55 * r_cellH, r_cellW / (0.65 * max(n_char, 1)));   % [pt] largest size inside the cell
    r_font = max(5, min([r_fit, max(ax.FontSize, 0.4 * r_cellH), 1.4 * ax.FontSize]));
    set(h_text, "FontSize", r_font, "FontWeight", "bold");

    % Color of each text: white on a dark background, black on a light one
    rm_pos = vertcat(h_text.Position);
    M = full(d.c_matrix{G.i_time});
    rv_v = M(sub2ind(size(M), rm_pos(:, 2), rm_pos(:, 1)));
    if G.Display == "pattern"
        rm_back = repmat([1 1 1], numel(rv_v), 1);
        if d.s_pattern == "circle"
            rm_back = repmat(plt.Pattern.MarkerFaceColor, numel(rv_v), 1);
        end
    else
        if G.Display == "magnitude"
            rv_v = log10(abs(rv_v));
        elseif G.Display == "signedlog"         % as update_scene: [L0 L1 floor] in the colorbar
            rv_p = plt.Colorbar.UserData;
            rv_v = sign(rv_v) .* min(max((log10(abs(rv_v)) - rv_p(1) + rv_p(3)) / (rv_p(2) - rv_p(1) + rv_p(3)), 0), 1);
        end
        rm_map = colormap(ax);
        rv_lim = ax.CLim;
        rv_k = round(1 + (size(rm_map, 1) - 1) * (rv_v - rv_lim(1)) / (rv_lim(2) - rv_lim(1)));
        rm_back = rm_map(min(max(rv_k, 1), size(rm_map, 1)), :);
    end
    lv_dark = rm_back * [0.299; 0.587; 0.114] < 0.55;
    set(h_text(lv_dark), "Color", [1 1 1]);
    set(h_text(~lv_dark), "Color", [0 0 0]);
end
