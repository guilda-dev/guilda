function func = pf_equation(net,w,sv_load,useInt,x,Ymat)
% Power flow equations of the CPF at x = [unknowns; lambda] (layout w, see build_layout).
% The loads of the buses sv_load (all loads when useInt) are scaled by (1 + lambda). With
% useInt an induction motor (component.motor.abstract) injects its getCompPQ power as it
% is, with its load torque constant T0 (input 1) scaled by (1 + lambda) in place of its
% power, and all its state equations are solved (dx = 0); it is not part of the power PQG
% that fixes the P of a generator.
% On a bus with w.rv_Qfix not NaN (switched to PQ by Limits "Q"), the components of
% w.c_lvFree inject Q = w.rv_Qfix in place of their own Q.
    arguments (Input)
        net                   % Analysed network.
        w       (1,1) struct  % Variable layout (output of build_layout).
        sv_load               % Tags of the buses whose loads are scaled.
        useInt                % True to use the internal states of the components.
        x       (:,1) double  % Point [unknowns; lambda].
        Ymat                  % [pu] Bus admittance matrix (complex).
    end
    arguments (Output)
        func    (:,1) double  % Residuals of the solved equations.
    end
    bus = net.a_Bus;

    lambda = x(end);
    x = w.rm_BusEM * x(1:end-1) + w.CONSTANT;

    V = x(w.rv_BusVi);
    V = V(1:2:end) .* exp(1j*V(2:2:end));
    I = Ymat * V;

    PQ = V .* conj(I);

    nbus = numel(bus);
    func = cell(nbus,1);
    for i=1:nbus

        i_Bus = bus{i};
        V_Bus = x(i_Bus.iv_CPFV);

        a_Comp = i_Bus.a_Component;
        n_Comp = numel(a_Comp);
        f_Comp = cell(n_Comp,1);

        PQG = zeros(2,1);
        PQC = zeros(2,1);

        for j=1:n_Comp
            i_Comp = a_Comp{j};
            X_Comp = x(i_Comp.iv_CPFX);

            compSeq = i_Comp.c_Vequilibrium * conj(i_Comp.c_Iequilibrium);

            isLoad  = ismember(i_Bus.s_tag,sv_load);

            Ueq = i_Comp.rv_Uequilibrium;
            if useInt && isa(i_Comp, "component.motor.abstract")
                Ueq(1)    = Ueq(1) * (1 + lambda);
                PQC       = PQC + i_Comp.f_PQ2Bus(X_Comp,V_Bus,Ueq);
                f_Comp{j} = i_Comp.f_dx([],X_Comp,[V_Bus(1)*cos(V_Bus(2));V_Bus(1)*sin(V_Bus(2))],Ueq);
                continue
            end
            PQG = PQG + i_Comp.f_PQ2Bus(X_Comp,V_Bus,Ueq) * ~isLoad;
            PQC = PQC + i_Comp.f_PQ2Bus(X_Comp,V_Bus,Ueq) * (1 + lambda * or(isLoad, useInt));

            if ~isempty(X_Comp)
                Fdx       = i_Comp.f_dx([],X_Comp,[V_Bus(1)*cos(V_Bus(2));V_Bus(1)*sin(V_Bus(2))],Ueq);
                Fdx(1)    = PQG(1)-real(compSeq);
                f_Comp{j} = Fdx;
            end
        end

        if ~isnan(w.rv_Qfix(i))
            PQC(2) = w.rv_Qfix(i) + fixed_q(i_Bus, w.c_lvFree{i}, V_Bus, lambda * ismember(i_Bus.s_tag, sv_load));
        end

        func{i} = [ [real(PQ(i));imag(PQ(i))] - PQC; f_Comp{:} ];
    end

    func = w.rm_BusRM * vertcat(func{:});
end


function r_Q = fixed_q(i_Bus, lv_free, V_Bus, r_scale)
% Q of the components of the bus that are not generators (Q given in powerflow), scaled
% by (1 + r_scale) as in pf_equation (Limits "Q" is used only without useInt: the
% components inject their equilibrium powers)
    r_Q = 0;
    a_Comp = i_Bus.a_Component;
    for j = find(~lv_free(:)).'
        i_Comp = a_Comp{j};
        PQ_j = i_Comp.f_PQ2Bus([], V_Bus, i_Comp.rv_Uequilibrium);
        r_Q  = r_Q + PQ_j(2) * (1 + r_scale);
    end
end
