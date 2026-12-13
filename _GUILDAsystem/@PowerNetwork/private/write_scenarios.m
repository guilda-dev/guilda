function i_file = write_scenarios(net, path, i_file, f_done)
% Write each scenario of net to <path>/scenario/<tag>.json (net.export).
%
% Nothing is written, and no folder made, when net has no scenarios. Inf and NaN are
% written as Infinity and NaN (read back by jsondecode). Each scenario is one file of the
% progress of net.export: f_done(i_file, "scenario/<tag>.json").
    arguments (Input)
        net PowerNetwork   % Network whose scenarios are written.
        path (1,1) string  % Model folder.
        i_file (1,1) double  % Number of the files written before.
        f_done               % Called as f_done(i_file, s_name) when a file is written. <@Type> function_handle
    end
    arguments (Output)
        i_file (1,1) double  % Number of the files written, these included.
    end
    if isempty(net.a_Scenario)
        return
    end
    s_dir = fullfile(path, "scenario");
    mkdir(s_dir);
    for k = 1:numel(net.a_Scenario)
        sc = net.a_Scenario{k};
        s_json = jsonencode(sc.to_json_struct(), PrettyPrint=true, ConvertInfAndNaN=false);
        writelines(s_json, fullfile(s_dir, sc.s_tag + ".json"));
        i_file = i_file + 1;
        f_done(i_file, "scenario/" + sc.s_tag + ".json");
    end
end
