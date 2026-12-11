function [s_profile, s_file] = video_profile(s_file, sv_profile)
% Choose the VideoWriter profile of export_video and the file it writes.
%
% "MPEG-4" when it is in sv_profile, with s_file unchanged. Otherwise "Motion JPEG AVI",
% with the extension of s_file replaced by .avi (added when s_file has none), and the
% warning GUILDA:GraphBase:VideoProfile names the file written.
    arguments (Input)
        s_file (1,1) string      % Path of the video file asked for.
        sv_profile (1,:) string  % Names of the VideoWriter profiles of this MATLAB ({VideoWriter.getProfiles.Name}).
    end
    arguments (Output)
        s_profile (1,1) string  % Profile to give VideoWriter.
        s_file (1,1) string     % Path of the video file to write.
    end
    if any(sv_profile == "MPEG-4")
        s_profile = "MPEG-4";
        return
    end
    s_profile = "Motion JPEG AVI";
    [s_folder, s_name] = fileparts(s_file);
    s_file = fullfile(s_folder, s_name + ".avi");
    show_msg("warning", "GUILDA:GraphBase:VideoProfile", s_file);
end
