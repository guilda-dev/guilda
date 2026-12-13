function f = dialogFcn(obj,t,x,flag)
% Show the time reached in the dialog (output function of mode "dialog").
    arguments (Input)
        obj
        t     % [s] Time of the solver (empty or [t0 tend] at "init", empty at "done").
        x     % States of the solver.
        flag  % "init", "done", "break" or empty.
    end
    arguments (Output)
        f  % True to stop the integration (always false).
    end
    [f,t,flag] = obj.time_keeper(t,x,flag);
    if isempty(flag) && ~isempty(t)
        obj.show_time(t(end));
    end
end
