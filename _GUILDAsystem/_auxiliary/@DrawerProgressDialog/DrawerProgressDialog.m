classdef DrawerProgressDialog < auxiliary
% Progress dialog of a process with declared stages: a bar that follows measured fractions.
%
% The dialog opens when the object is made and closes when it is deleted (callers delete
% it with onCleanup, so it closes on an error too). It shows the stage, a free detail text
% and a bar with its percentage:
%
%   Stage 2/3: Integration
%   t = 1.25 s / 10.00 s (phase 2)
%   [=========-----------]  42 %
%
% The caller declares the stages of the process when it makes the dialog, with the share
% of the bar of each stage (Weights, equal shares when omitted). set_stage(k, s_detail)
% starts stage k: the bar moves to the start of the stage. update(r_fraction, s_detail)
% gives the measured part of the current stage that is done (0 to 1: a step count, the
% time reached, the distance to a threshold), never a guess. A stage that cannot be
% measured is not updated: the bar stays at its start until the next stage begins. There
% is no indeterminate or moving bar. The bar never goes back within one dialog: a smaller
% value than the one shown (a later stage restarting, a solver retrying) leaves the bar
% where it is.
%
% The text always fits: it wraps, and the dialog grows (never shrinks during a run) to the
% height of the stage line and the detail text, which may have several lines (newline).
% Outside the GUILDA app the dialog is a small window of its own titled with the name of
% the process; inside the app (a visible figure with Tag "GUILDA:app") it is a panel in the
% middle of the app window. The screen is redrawn with drawnow limitrate when a stage
% starts or the bar moves by a pixel, and for a new detail text alone at most every
% 0.05 s, so update can be called at every iteration. Under matlab -batch, or when MATLAB
% shows no figure windows, nothing is drawn; the object still keeps the state (i_stage,
% r_fraction, r_value, s_detail). When the user closes the window, the process goes on
% and nothing more is drawn.
%
% Public interface (for analyses and exports):
%
% - obj = DrawerProgressDialog(s_title, sv_stage, Weights=rv_weight)
% - obj.set_stage(k, s_detail)        start stage k (s_detail: "" by default)
% - obj.update(r_fraction, s_detail)  measured fraction of the current stage (s_detail kept when omitted)
% - delete(obj)                       close the dialog
%
% Most callers use it through ProgressGUILDA, which chooses between this dialog, lines in
% the Command Window and nothing (the Progress option of the analyses).
%
% <@Examples>
% ```matlab
% dlg = DrawerProgressDialog("Export of the video", ["Preparing", "Frames", "Writing"], Weights=[0.1, 0.8, 0.1]);
% c_dlg = onCleanup(@() delete(dlg));
% dlg.set_stage(1, "Reading the result...");
% dlg.set_stage(2);
% for k = 1:200
%     dlg.update(k/200, sprintf("Frame %d of %d", k, 200));
% end
% dlg.set_stage(3, "Writing GUILDAvideo.mp4");
% ```
%
% See also ProgressGUILDA
    properties(SetAccess=private) % State
        s_title (1,1) string = ""        % Title of the dialog (name of the process).
        sv_stage (1,:) string            % Names of the stages.
        rv_weight (1,:) double           % Share of the bar of each stage (sum 1).
        i_stage (1,1) double = 0         % Current stage (0 before the first set_stage).
        r_fraction (1,1) double = 0      % Measured part of the current stage that is done, 0 to 1.
        r_value (1,1) double = 0         % Value of the bar, 0 to 1 (the largest reached).
        s_detail (1,1) string = ""       % Detail text under the stage line.
    end

    properties(Access=private) % Drawing
        h_container = []                 % Own uifigure, or uipanel in the app window; [] when nothing is drawn.
        sct_h = struct()                 % Handles: stage, detail (uilabel), track, fill (uipanel), percent (uilabel).
        r_width (1,1) double = 460       % [px] Width of the dialog.
        r_height (1,1) double = 0        % [px] Height of the dialog (it only grows).
        r_drawn = []                     % Value of tic at the last drawing ([] before the first).
        r_wDrawn (1,1) double = 0        % [px] Width of the fill of the bar at the last drawing.
    end

    methods
        function obj = DrawerProgressDialog(s_title, sv_stage, opt)
        % Open the dialog of a process with its stages (nothing under matlab -batch).
            arguments (Input)
                s_title  (1,1) string               % Title: name of the process, e.g. "Time simulation".
                sv_stage (1,:) string {mustBeNonempty} = "Calculation"  % Names of the stages, in order.
                opt.Weights (1,:) double {mustBeNonnegative} = []  % Share of the bar of each stage (normalized; equal shares when empty).
            end
            arguments (Output)
                obj  % The dialog.
            end
            rv_weight = opt.Weights;
            if isempty(rv_weight)
                rv_weight = ones(size(sv_stage));
            end
            if numel(rv_weight) ~= numel(sv_stage) || sum(rv_weight) <= 0
                error("GUILDA:DrawerProgressDialog:Weights", "%s", ...
                      msg("GUILDA:DrawerProgressDialog:Weights", numel(sv_stage)));
            end
            obj.s_title   = s_title;
            obj.sv_stage  = sv_stage;
            obj.rv_weight = rv_weight / sum(rv_weight);
            if batchStartupOptionUsed || ~feature("ShowFigureWindows")
                return          % no window to show it in
            end

            % The window (or the panel in the app window) with the stage line, the detail
            % text, and the bar (a track with a fill) with its percentage; draw places them
            r_pad = 14;
            h_app = findall(groot, "Type", "figure", "Tag", "GUILDA:app", "Visible", "on");
            if isempty(h_app)
                rv_screen = get(groot, "ScreenSize");
                obj.h_container = uifigure("Name", s_title, "Resize", "off", "Visible", "off", ...
                    "Tag", "GUILDA:DrawerProgressDialog", "HandleVisibility", "off", ...
                    "Position", [rv_screen(3)/2 - obj.r_width/2, rv_screen(4)/2, obj.r_width, 100]);
            else
                rv_app = getpixelposition(h_app(1));
                obj.h_container = uipanel(h_app(1), "Title", s_title, "FontWeight", "bold", ...
                    "BorderType", "line", "BackgroundColor", [1 1 1], "Tag", "GUILDA:DrawerProgressDialog", ...
                    "Position", [rv_app(3)/2 - obj.r_width/2, rv_app(4)/2, obj.r_width, 100]);
            end
            r_inner = obj.r_width - 2*r_pad;
            obj.sct_h.stage   = uilabel(obj.h_container, "Text", "", "FontWeight", "bold", "FontSize", 13, ...
                "WordWrap", "on", "VerticalAlignment", "top", "Position", [r_pad, 0, r_inner, 18]);
            obj.sct_h.detail  = uilabel(obj.h_container, "Text", "", "FontSize", 12, ...
                "WordWrap", "on", "VerticalAlignment", "top", "Position", [r_pad, 0, r_inner, 16]);
            obj.sct_h.track   = uipanel(obj.h_container, "BorderType", "none", ...
                "BackgroundColor", [0.88 0.90 0.92], "Position", [r_pad, r_pad, r_inner - 52, 12]);
            obj.sct_h.fill    = uipanel(obj.h_container, "BorderType", "none", ...
                "BackgroundColor", [0.00 0.36 0.60], "Visible", "off", "Position", [r_pad, r_pad, 1, 12]);
            obj.sct_h.percent = uilabel(obj.h_container, "Text", "0 %", "FontSize", 12, ...
                "HorizontalAlignment", "right", "Position", [obj.r_width - r_pad - 46, r_pad - 3, 46, 18]);
            obj.draw(true);
            if isa(obj.h_container, "matlab.ui.Figure")
                obj.h_container.Visible = "on";
            end
            drawnow limitrate
        end

        function delete(obj)
        % Close the dialog.
            % No arguments block: a delete with one is not the destructor (isvalid stays true).
            if ~isempty(obj.h_container) && isvalid(obj.h_container)
                delete(obj.h_container);
            end
        end

        set_stage(obj, k, s_detail)
        update(obj, r_fraction, s_detail)
    end

    methods(Access=private)
        draw(obj, l_now)
    end
end
