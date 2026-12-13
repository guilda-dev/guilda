function sct_ctl = control_list(obj)
% Controls of the panel of show_controls: Display, ColorLimits, Tolerance and, with groupings in the data, Group.
%
% ColorLimits has an Auto checkbox ([NaN NaN]: limits over all samples); while it is
% checked the spinners show the limits in use (the CLim of the axes; for "signedlog" the
% limits of log10|value|). It is disabled for
% "pattern", which has no colors. The time is in the playback bar. See
% GraphBase.control_list for the fields.
    arguments (Input)
        obj
    end
    arguments (Output)
        sct_ctl struct  % Controls of the panel, one row each.
    end
    sct_ctl = struct( ...
        "Property",  {"Display", "ColorLimits", "Tolerance"}, ...
        "Widget",    {"dropdown", "range", "spinner"}, ...
        "Items",     {["pattern" "magnitude" "value" "signedlog"], @limits_in_use, []}, ...
        "Limits",    {[], [], [0 Inf]}, ...
        "Step",      {[], 0.1, []}, ...
        "Label",     {"Display", "Color limits", "Tolerance"}, ...
        "Group",     {"View", "Color", "View"}, ...
        "EnableFcn", {[], @(G) G.Display ~= "pattern", []});
    if ~isempty(obj.sct_data) && ~isempty(obj.sct_data.sv_grouping)
        sct_ctl(end+1) = struct("Property", "Group", "Widget", "dropdown", "Items", obj.sct_data.sv_grouping, ...
            "Limits", [], "Step", [], "Label", "Group", "Group", "View", "EnableFcn", []);
    end
end


function rv_lim = limits_in_use(G)
% Color limits in use: the CLim of the axes, or the limits of log10|value| for "signedlog".
    arguments (Input)
        G   % The graph (GraphMatrix).
    end
    arguments (Output)
        rv_lim (1,2) double  % [min max].
    end
    rv_lim = G.ax(1).CLim;
    if G.Display == "signedlog" && numel(G.sct_plt.Colorbar.UserData) == 3
        rv_lim = G.sct_plt.Colorbar.UserData(1:2);
    end
end
