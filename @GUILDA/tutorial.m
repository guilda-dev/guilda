function s_file = tutorial(Page, opt)
% Open a tutorial page (a Live Script of _GUILDAtutorial) in the Live Editor.
%
% Without an argument it opens the table of contents Main.mlx. Page names the page to
% open, so no path has to be typed; the path is built from GUILDA.pwd and does not
% depend on the current folder. The name is case-sensitive; Tab completion offers the
% names.
%
% - "Main": the table of contents, Main.mlx.
% - "Step1" ... "Step12": the Steps, Step<N>_*.mlx (e.g. "Step5" is Step5_SimulationScenario.mlx).
% - "CheatSheet": Supplement_CheetSheet.mlx, "Tools": Supplement_Tools.mlx,
%   "ControllerRetrofit": ClassManual/Controller_Retrofit.mlx.
% - "TransientStability", "RenewableFrequency", "RetrofitStability": the hands-on
%   courses, the folder HandsOn-<Page>; Stage (1 to 4, default 1) chooses the file
%   Stage<Stage>_*.mlx of the course. Stage is an error for any other page.
%
% With an output, the full path of the page is returned and the page is not opened
% (MATLAB cannot open a Live Script without the desktop, e.g. under `matlab -batch`).
% Without an output the page is opened, the equivalent command is printed and nothing is
% returned.
%
% <@Examples>
% ```matlab
% GUILDA.tutorial                                 % Main.mlx
% GUILDA.tutorial("Step5")                        % Step5_SimulationScenario.mlx
% GUILDA.tutorial("TransientStability")           % HandsOn-TransientStability/Stage1_Task.mlx
% GUILDA.tutorial("TransientStability", Stage=3)  % HandsOn-TransientStability/Stage3_Explore.mlx
% s_file = GUILDA.tutorial("CheatSheet")          % the path only; nothing opens
% ```
%
% See also GUILDA.doc
    arguments (Input)
        Page (1,1) string {mustBeMember(Page, ["Main", "Step1", "Step2", "Step3", "Step4", "Step5", "Step6", "Step7", "Step8", "Step9", "Step10", "Step11", "Step12", "CheatSheet", "Tools", "ControllerRetrofit", "TransientStability", "RenewableFrequency", "RetrofitStability"])} = "Main"  % Page to open: "Main", "Step1"-"Step12", "CheatSheet", "Tools", "ControllerRetrofit" or a hands-on course ("TransientStability", "RenewableFrequency", "RetrofitStability").
        opt.Stage (1,1) double {mustBeInteger, mustBeInRange(opt.Stage, 1, 4)}  % Stage of a hands-on course, 1 to 4 (default 1); an error for the other pages.
    end
    arguments (Output)
        s_file (1,1) string  % Full path of the page (with an output the page is not opened).
    end

    s_root = fullfile(GUILDA.pwd, "_GUILDAtutorial");
    l_handson = ismember(Page, ["TransientStability", "RenewableFrequency", "RetrofitStability"]);
    if isfield(opt, "Stage") && ~l_handson
        error(msg("GUILDA:tutorial:StageNotHandsOn", Page))
    end
    s_call = """" + Page + """";
    switch Page
        case "Main"
            sct_file = dir(fullfile(s_root, "Main.mlx"));
        case "CheatSheet"
            sct_file = dir(fullfile(s_root, "Supplement_CheetSheet.mlx"));
        case "Tools"
            sct_file = dir(fullfile(s_root, "Supplement_Tools.mlx"));
        case "ControllerRetrofit"
            sct_file = dir(fullfile(s_root, "ClassManual", "Controller_Retrofit.mlx"));
        otherwise
            if l_handson
                n_stage = 1;
                if isfield(opt, "Stage")
                    n_stage = opt.Stage;
                    s_call  = s_call + ", Stage=" + n_stage;
                end
                sct_file = dir(fullfile(s_root, "HandsOn-" + Page, "Stage" + n_stage + "_*.mlx"));
            else
                sct_file = dir(fullfile(s_root, Page + "_*.mlx"));    % "Step5" -> Step5_*.mlx
            end
    end
    if isempty(sct_file)
        error(msg("GUILDA:tutorial:PageNotFound", Page))
    end
    s_file = string(fullfile(sct_file(1).folder, sct_file(1).name));

    if nargout == 0
        disp(" === Tutorial ===")
        disp(" >> GUILDA.tutorial(" + s_call + ")")
        open(s_file)
        disp(" ")
        clear s_file    % no "ans" in the Command Window
    end
end
