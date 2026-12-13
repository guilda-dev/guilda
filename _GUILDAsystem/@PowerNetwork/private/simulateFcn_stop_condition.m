function sct_stop = simulateFcn_stop_condition(net, sct_dae, sct_options)
% Stop conditions of StopOnOutOfStep and StopOnFrequency for SolverODE.solve (sct_dae.sct_stop).
%
% StopOnOutOfStep watches local angles, without a reference machine: the internal angle
% delta of each component with the state delta minus the angle of its terminal bus
% voltage, and the angle across each branch (the angle of the voltage at its from end
% minus that at its to end, minus the phase shift of a transformer; NaN, a line, counts
% as 0). SolverODE.solve stops the run when one of them reaches +-StopAngle; it leaves out
% a tripped component, an open branch and a faulted bus in each phase. StopOnFrequency
% watches the components with the state omega (the speed deviation from the network
% frequency [pu]: synchronous generators, VSG): the run stops when |omega| of one that is
% not tripped reaches StopFrequency. Empty when neither is asked.
    arguments (Input)
        net                       % Network of the run (phase shifts of the branches).
        sct_dae     (1,1) struct  % Data of the run (simulateFcn_blocks).
        sct_options (1,1) struct  % Options of simulate (StopOnOutOfStep, StopAngle, StopOnFrequency, StopFrequency).
    end
    arguments (Output)
        sct_stop struct  % l_angle, r_angle [deg], iv_delta, iv_deltaComp, iv_deltaBus (rows of tab_variable, positions in c_comp and sv_bus), im_branchBus, rv_shift [rad]; l_freq, r_freq [pu], iv_omega, iv_omegaComp. struct([]) when no stop is asked.
    end
    sct_stop = struct([]);
    if ~sct_options.StopOnOutOfStep && ~sct_options.StopOnFrequency
        return
    end
    tab   = sct_dae.tab_variable;
    lv_x  = tab.Kind == "x" & ismember(tab.Owner, sct_dae.sv_comp);
    iv_d  = find(lv_x & tab.Name == "delta");
    iv_w  = find(lv_x & tab.Name == "omega");
    [~, iv_dComp] = ismember(tab.Owner(iv_d), sct_dae.sv_comp);
    [~, iv_wComp] = ismember(tab.Owner(iv_w), sct_dae.sv_comp);
    rv_shift = zeros(numel(net.a_Branch), 1);
    for k = 1:numel(net.a_Branch)
        r_phase = net.a_Branch{k}.tab_parameter.dynamics.phase;
        if ~isnan(r_phase)
            rv_shift(k) = r_phase;
        end
    end
    sct_stop = struct();
    sct_stop.l_angle      = sct_options.StopOnOutOfStep;
    sct_stop.r_angle      = sct_options.StopAngle;
    sct_stop.iv_delta     = iv_d;
    sct_stop.iv_deltaComp = iv_dComp;
    sct_stop.iv_deltaBus  = reshape(cellfun(@(b) b.i_bus, sct_dae.c_comp(iv_dComp)), [], 1);
    sct_stop.im_branchBus = sct_dae.im_branchBus;
    sct_stop.rv_shift     = rv_shift;
    sct_stop.l_freq       = sct_options.StopOnFrequency;
    sct_stop.r_freq       = sct_options.StopFrequency;
    sct_stop.iv_omega     = iv_w;
    sct_stop.iv_omegaComp = iv_wComp;
end
