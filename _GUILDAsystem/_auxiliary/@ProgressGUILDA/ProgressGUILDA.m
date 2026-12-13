classdef ProgressGUILDA < auxiliary
% Progress display of an analysis: a dialog, lines in the Command Window, or nothing.
%
% The analyses create one per run from their Progress option: net.calculate_powerflow,
% net.calculate_fixed_input_powerflow, net.calculate_continuation_powerflow,
% net.calculate_optimal_powerflow and net.simulate. The solver calls one object whatever
% the mode. The mode is
%
% - "dialog": a DrawerProgressDialog, which opens at once and closes when this object is
%   deleted (the analyses delete it with onCleanup, also on an error). Under matlab -batch,
%   or when MATLAB shows no figure windows, "dialog" becomes "none".
% - "disp": set_stage prints the stage line and its detail, update prints each new detail
%   as one line in the Command Window (the time simulation prints its text bar instead).
% - "none": nothing.
%
% true and false are taken as "dialog" and "none".
%
% Stages: the analysis declares the stages of the run (Stages, and Weights for their share
% of the bar; one stage "Calculation" by default), starts each with set_stage(k, s_detail)
% and gives the measured part of the current stage with update(r_fraction, s_detail) (see
% DrawerProgressDialog: the bar follows measured quantities only, never goes back, and a
% stage that cannot be measured stays at its start). update(s_text, r_fraction), with the
% text first, is the older form kept for the power flow analyses: the text is the detail
% and an omitted r_fraction (NaN) does not move the bar.
%
% Time simulation: SolverODE.solve passes OutputFcn and Events to the MATLAB ode object and
% sets timeoffset and phase before each phase. They show the time reached (the dialog: the
% fraction (t - t0)/(tend - t0) of the integration stage; "disp": the text bar) and stop the
% integration when the run takes longer than timelimit (ToBeContinue, message).
%
% See also DrawerProgressDialog, SolverODE, SolverPF, SolverCPF, SolverOPF
    properties % Time simulation (set by SolverODE.solve)
        message (1,1) string = "|"      % Text printed at the end of the phase of a time simulation (the outcome of the phase).
        timeoffset (1,1) double = 0     % [s] Start time of the current phase (ode times start at 0).
        phase (1,1) double = 0          % Number of the current phase.
    end

    properties(SetAccess=protected) % Callbacks
        OutputFcn = @(t,x,flag) false;  % Output function given to the ode solver options (OutputFcn). <@Type> function_handle
    end

    properties(SetAccess=protected) % State (read by the analyses and the tests)
        mode                            % Display mode: "none", "disp" or "dialog".
        s_title (1,1) string = ""       % Title of the dialog (name of the analysis).
        sv_stage (1,:) string = "Calculation"  % Names of the stages of the run.
        i_stage (1,1) double = 0        % Current stage (0 before the first set_stage).
        s_detail (1,1) string = ""      % Last detail text.
        r_fraction (1,1) double = NaN   % Last measured part of the current stage (NaN: none yet).
        timelimit                       % [s] Limit of the wall-clock time of the whole run.
        tlim                            % [s] Simulation time [t0, tend].
        tspan                           % [s] Length of the simulation time.
        tlast                           % [s] Time of the last update of the text bar ([] before its header).
        last_warn                       % Last warning when the text bar was drawn.
        start_time                      % Value of tic at the start of the run (TimeLimit).
        ToBeContinue = true;            % False when the run exceeded timelimit.
        dialog = [];                    % DrawerProgressDialog (mode "dialog"); [] otherwise.
    end

    methods
        function obj = ProgressGUILDA(mode, s_title, t_simulate, timelimit, opt)
        % Create the progress display of an analysis (the dialog opens at once).
            arguments (Input)
                mode                      = "disp"  % Display mode: "dialog", "disp", "none" (text), true ("dialog") or false ("none").
                s_title    (1,1) string   = ""      % Title of the dialog (name of the analysis).
                t_simulate (1,:) double   = [0,100] % [s] Simulation time [t0, tend] (time simulation only).
                timelimit  (1,1) double {mustBePositive} = inf;  % [s] Limit of the wall-clock time of the whole run (time simulation only).
                opt.Stages (1,:) string {mustBeNonempty} = "Calculation"  % Names of the stages of the run.
                opt.Weights (1,:) double = []      % Share of the bar of each stage (equal when empty); see DrawerProgressDialog.
            end
            arguments (Output)
                obj  % The progress display.
            end
            if islogical(mode) || isnumeric(mode)
                sv_mode = ["none", "dialog"];
                mode = sv_mode(1 + logical(mode));
            end
            mustBeTextScalar(mode);
            mode = string(mode);
            mustBeMember(mode, ["none","disp","dialog"]);
            if mode == "dialog" && (batchStartupOptionUsed || ~feature("ShowFigureWindows"))
                mode = "none";      % no window to show it in
            end
            obj.mode      = mode;
            obj.s_title   = s_title;
            obj.sv_stage  = opt.Stages;
            obj.timelimit = timelimit;
            obj.tlim      = t_simulate;
            obj.tspan     = t_simulate(end)-t_simulate(1);
            obj.start_time = tic;
            if mode == "dialog"
                obj.dialog = DrawerProgressDialog(s_title, opt.Stages, Weights=opt.Weights);
            end
        end

        function set.mode(obj,val)
            switch val
                case 'none'
                    obj.OutputFcn = @obj.time_keeper;   %#ok
                case 'disp'
                    obj.OutputFcn = @obj.dispFcn;       %#ok
                case 'dialog'
                    obj.OutputFcn = @obj.dialogFcn;     %#ok
            end
            obj.mode = val;
        end

        function delete(obj)
        % Close the dialog.
            % No arguments block: a delete with one is not the destructor (isvalid stays true).
            if ~isempty(obj.dialog) && isvalid(obj.dialog)
                delete(obj.dialog);
            end
        end

        set_stage(obj, k, s_detail)
        stop = update(obj, value, s_detail)
        f = dialogFcn(obj,t,x,flag)
        f = dispFcn(obj,t,x,flag)
        [f,t,flag] = time_keeper(obj,t,~,flag)
        [value,isterminal,direction] = Events(obj,t)
    end

    methods(Access=private)
        disp_header(obj, t)
        disp_init(obj,t)
        show_time(obj, t)
    end
end
