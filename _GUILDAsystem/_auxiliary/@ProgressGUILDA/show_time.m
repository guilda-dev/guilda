function show_time(obj, t)
% Give the time reached to the display: fraction (t - t0)/(tend - t0) and the detail "t = ... s / ... s (phase p)".
    arguments (Input)
        obj
        t (1,1) double  % [s] Time reached (simulation time, not shifted).
    end
    obj.update((t - obj.tlim(1))/obj.tspan, sprintf("t = %.2f s / %.2f s (phase %d)", t, obj.tlim(end), obj.phase));
end
