function [sct_solution, flag, output] = solve(obj, prob, x0, tab_bus, tab_component, tab_branch, sct_options)
% Solve an optimal power flow problem and return the solution.
%
% Solves the problem prob (built by net.build_opf_problem, or given by the user) from the
% initial point x0 with the solver options of sct_options, and returns the solution as a
% struct; the problem is not built again and no network object is read. The tables of the
% buses, components and branches (the data the problem was built from) give the rows of
% the result tables; the flows of the branches are computed from the solved bus voltages.
% The caller builds the ResultOPF. A problem without the variables of the buses and
% components (or with other sizes) stops with GUILDA:SolverOPF:ProblemMismatch. With
% sct_options.WarmStart, the bus values of x0 are replaced by the bus voltages of the last
% solved "AC OPF" when it was solved for the same bus tags (in the same order); the solver
% keeps only these voltages, with their bus tags (see SolverOPF). Called by
% net.calculate_optimal_powerflow; calling it directly is for advanced use. Without
% Optimization Toolbox it stops with GUILDA:require_toolbox:Unavailable before anything is
% solved.
    arguments (Input)
        obj                       % Solver (net.solver_OPF).
        prob                      % optimproblem to solve; it holds the variables of the problem built from the tables.
        x0  (1,1) struct          % Initial point: values by variable name.
        tab_bus       table       % Buses (see build_problem).
        tab_component table       % Components (see build_problem).
        tab_branch    table       % Branches (see build_problem).
        sct_options (1,1) struct  % Options of calculate_optimal_powerflow: Method, Solver, Tolerance, MaxIteration, Verbose, PlotFcn, WarmStart (see optimoption), Progress (a mode or a ProgressGUILDA to use; "none" when absent).
    end
    arguments (Output)
        sct_solution  % tab_bus, tab_cub, tab_branch, r_cost, lambda, OPFprob and sct_iteration (fmincon only; see ResultOPF).
        flag          % exitflag of solve (positive = solved).
        output        % Solver details; output.message describes the outcome.
    end
    tools.require_toolbox("optim", "OPF");
    if ~isa(prob, "optim.problemdef.OptimizationProblem")
        error(msg("GUILDA:SolverOPF:InvalidProblem"))
    end
    s_method = sct_options.Method;
    sv_bus   = string(tab_bus.Properties.RowNames);
    sv_com   = string(tab_component.Properties.RowNames);
    sv_br    = string(tab_branch.Properties.RowNames);

    % The problem must hold the variables that the result tables are read from, with their
    % sizes: buses [Varg; V] and components [P; Q] in "AC OPF", one value each in
    % "DC OPF", the components only in "ELD"
    rv_n   = struct("AC_OPF", [2 2], "DC_OPF", [1 1], "ELD", [0 1]).(replace(s_method, " ", "_"));
    c_name = {sv_bus, sv_com};
    sv_bad = strings(0,1);
    for k = find(rv_n)
        lv_bad = arrayfun(@(s) ~isfield(prob.Variables, s) ...
            || ~isequal(size(prob.Variables.(s)), [rv_n(k) 1]), c_name{k});
        sv_bad = [sv_bad; c_name{k}(lv_bad)]; %#ok<AGROW>
    end
    if ~isempty(sv_bad)
        % with its identifier, so that initialize(Method="OPF") can read it as a split network
        error("GUILDA:SolverOPF:ProblemMismatch", "%s", msg("GUILDA:SolverOPF:ProblemMismatch", s_method, join(sort(sv_bad), ", ")))
    end

    if sct_options.WarmStart && ~isempty(obj.sv_warmBus) && isequal(obj.sv_warmBus, sv_bus)
        x0 = start_point(x0, sv_bus, obj.rm_Vwarm, s_method);
    end

    % solve OPF problem; fmincon records every iteration through its OutputFcn (the nested
    % record below), next to the PlotFcn of the call. Options is the last pair of c_nv.
    [s_solver, c_nv] = obj.optimoption(prob, sct_options);
    [rm_x, rv_k, rv_f, rv_cv] = deal([]);
    % Progress: stage 2 "Solving" of Building the problem, Solving, Building the result (the
    % stages of net.calculate_optimal_powerflow). For fmincon, record measures each iteration:
    % the slower of the log distances of the relative first-order optimality and of the
    % relative constraint violation (the measures of the stopping test of fmincon) from their
    % start to their tolerances, or the iteration over MaxIterations
    % when that is further. linprog and quadprog give no iterations: the stage stays at its
    % start. A ProgressGUILDA given by the caller is used as it is
    prog = "none";
    if isfield(sct_options, "Progress"); prog = sct_options.Progress; end
    if ~isa(prog, "ProgressGUILDA")      % a mode: a display made here closes at the end or on an error
        prog   = ProgressGUILDA(prog, "Optimal power flow", Stages=["Building the problem", "Solving", "Building the result"], Weights=[0.15, 0.75, 0.1]);
        c_prog = onCleanup(@() delete(prog));  %#ok<NASGU>
    end
    rv_start    = [NaN, NaN];      % relative first-order optimality and constraint violation at the start (record)
    r_violScale = NaN;             % max(1, constraint violation at the start)
    if s_solver == "fmincon"
        c_nv{end}.OutputFcn = @record;
        o_fmc = c_nv{end};
        prog.set_stage(2, sprintf("%s with fmincon (%s)", s_method, o_fmc.Algorithm));
    else
        prog.set_stage(2, sprintf("%s with %s (no iteration information until it ends)", s_method, s_solver));
    end
    [sol,fval,flag,output,lambda] = solve(prob,x0,c_nv{:});
    if isstruct(fval)
        fval = sum(cell2mat(struct2cell(fval)));
    end
    sct_iteration = struct();
    if ~isempty(rv_k)
        sct_X = varindex(prob);
        for s_var = string(fieldnames(sct_X)).'
            sct_X.(s_var) = rm_x(sct_X.(s_var), :);
        end
        sct_iteration = struct("Iteration", rv_k, "Fval", rv_f, "ConstrViolation", rv_cv, "X", sct_X);
    end

    % Flows of the branch ends from the solved bus voltages (the problem has no branch
    % variables), added to sol by end name "<branch>_<bus>": [P; Q; Ireal; Iimag] into the
    % bus in "AC OPF", P in "DC OPF"; none in "ELD", which ignores the branches
    if s_method ~= "ELD"
        for k = 1:height(tab_branch)
            sv_end = [tab_branch.From(k), tab_branch.To(k)];
            rm_V   = [sol.(sv_end(1)), sol.(sv_end(2))];   % [Varg; V] ("AC OPF") or Varg of the two buses
            rv_V   = [1, 1];
            if s_method == "AC OPF"; rv_V = rm_V(2,:); end
            rm_flow = branch_flow(tab_branch(k,:), rv_V, rm_V(1,:), s_method);
            sol.(sv_br(k)+"_"+sv_end(1)) = rm_flow(:,1);
            sol.(sv_br(k)+"_"+sv_end(2)) = rm_flow(:,2);
        end
    end

    % Buses and connections. tab_cub has one row per connection to a bus, in bus order: the
    % components of the bus ("<component>"), then the branch ends at the bus
    % ("<branch>_<bus>"); each row is the injection into the bus (Iphasor, P, Q).
    rm_bus = [];
    rm_cub = [];
    sv_cub = [];
    for i_bus = 1:numel(sv_bus)
        s_bus  = sv_bus(i_bus);
        sv_c   = sv_com(tab_component.Bus == s_bus);
        sv_bra = string.empty(0,1);
        for i_bra = 1:numel(sv_br)
            if tab_branch.From(i_bra) == s_bus || tab_branch.To(i_bra) == s_bus
                sv_bra = [sv_bra; sv_br(i_bra)+"_"+s_bus];  %#ok<AGROW>
            end
        end
        sv_cub = [sv_cub; sv_c(:); sv_bra];                 %#ok<AGROW>

        switch s_method
            case "AC OPF"
                sol_V = sol.(s_bus);
                c_V   = sol_V(2) * exp(1j*sol_V(1));
                r_P   = 0;
                r_Q   = 0;
                c_I   = 0;
                for i_com = 1:numel(sv_c)
                    sol_com = sol.(sv_c(i_com));
                    Pcub = sol_com(1);
                    Qcub = sol_com(2);
                    Icub = (Pcub-1j*Qcub)/conj(c_V);
                    r_P  = r_P + Pcub;
                    r_Q  = r_Q + Qcub;
                    c_I  = c_I + Icub;
                    rm_cub = [rm_cub; [Icub,Pcub,Qcub]];                    %#ok<AGROW>
                end
                for i_bra = 1:numel(sv_bra)
                    sol_bra = sol.(sv_bra(i_bra));
                    rm_cub  = [rm_cub; [sol_bra(3)+1j*sol_bra(4),sol_bra(1),sol_bra(2)]]; %#ok<AGROW>
                end
                rm_bus = [rm_bus; [sol_V(1),sol_V(2),r_P,r_Q,c_V,c_I]];    %#ok<AGROW>

            case "DC OPF"
                rv_P   = arrayfun(@(c) sol.(c), sv_c);
                rv_Pbr = arrayfun(@(s) sol.(s), sv_bra);
                rm_cub = [rm_cub; rv_P(:); rv_Pbr(:)];                      %#ok<AGROW>
                rm_bus = [rm_bus; [sol.(s_bus), 1, sum(rv_P)]];             %#ok<AGROW>

            case "ELD"
                % branches are ignored in ELD, so the branch rows are NaN
                rv_P   = arrayfun(@(c) sol.(c), sv_c);
                rm_cub = [rm_cub; rv_P(:); nan(numel(sv_bra),1)];          %#ok<AGROW>
                rm_bus = [rm_bus; sum(rv_P)];                               %#ok<AGROW>
        end
    end
    switch s_method
        case "AC OPF"
            tab_busSol = array2table(rm_bus, "VariableNames",["Varg","V","P","Q","Vphasor","Iphasor"], "RowNames",sv_bus);
            tab_cub    = array2table(rm_cub, "VariableNames",["Iphasor","P","Q"], "RowNames",sv_cub);
        case "DC OPF"
            tab_busSol = array2table(rm_bus, "VariableNames",["Varg","V","P"], "RowNames",sv_bus);
            tab_cub    = array2table(rm_cub, "VariableNames","P", "RowNames",sv_cub);
        case "ELD"
            tab_busSol = array2table(rm_bus, "VariableNames","P", "RowNames",sv_bus);
            tab_cub    = array2table(rm_cub, "VariableNames","P", "RowNames",sv_cub);
    end

    % Branches: flows at both ends (from = From, to = To of the branch table), as power and
    % current flowing into the branch, the negative of the branch-end rows of tab_cub; NaN
    % in ELD, which ignores the branches
    n_br = height(tab_branch);
    cm_S = nan(n_br,2);
    cm_I = nan(n_br,2);
    for k = 1:n_br
        sv_end = sv_br(k) + "_" + [tab_branch.From(k), tab_branch.To(k)];
        for i_end = 1:2
            switch s_method
                case "AC OPF"
                    v = sol.(sv_end(i_end));
                    cm_S(k,i_end) = -(v(1) + 1j*v(2));
                    cm_I(k,i_end) = -(v(3) + 1j*v(4));
                case "DC OPF"
                    cm_S(k,i_end) = -sol.(sv_end(i_end));
            end
        end
    end
    if s_method == "AC OPF"
        tab_branchSol = table(real(cm_S(:,1)), imag(cm_S(:,1)), real(cm_S(:,2)), imag(cm_S(:,2)), ...
                              cm_I(:,1), cm_I(:,2), real(sum(cm_S,2)), imag(sum(cm_S,2)), ...
                              'VariableNames', ["Pfrom","Qfrom","Pto","Qto","Ifrom","Ito","Ploss","Qloss"], ...
                              'RowNames', sv_br);
    else
        tab_branchSol = table(real(cm_S(:,1)), real(cm_S(:,2)), real(sum(cm_S,2)), ...
                              'VariableNames', ["Pfrom","Pto","Ploss"], ...
                              'RowNames', sv_br);
    end

    sct_solution = struct("tab_bus", tab_busSol, "tab_cub", tab_cub, "tab_branch", tab_branchSol, ...
        "r_cost", fval, "lambda", lambda, "OPFprob", prob, "sct_iteration", sct_iteration);

    % keep the bus voltages of a solved AC OPF for the next warm start
    if s_method == "AC OPF" && flag > 0
        obj.sv_warmBus = sv_bus;
        obj.rm_Vwarm   = [tab_busSol.Varg, tab_busSol.V];
    end


    function stop = record(x, optimValues, state)
    % OutputFcn of fmincon: keep x, the objective and the constraint violation of each iteration.
        stop = false;
        if state == "iter"
            rm_x(:, end+1)  = x;
            rv_k(end+1)     = optimValues.iteration;
            rv_f(end+1)     = optimValues.fval;
            rv_cv(end+1)    = optimValues.constrviolation;
            if prog.mode == "none"
                return
            end
            % the relative measures of the stopping test of fmincon: the first-order
            % optimality over max(1, |gradient of the cost|inf) at the iterate and the
            % constraint violation over max(1, its value at the start)
            r_opt  = optimValues.firstorderopt;
            r_viol = optimValues.constrviolation;
            if isempty(r_opt);  r_opt  = NaN; end
            if isempty(r_viol); r_viol = NaN; end
            if isnan(r_violScale); r_violScale = max(1, r_viol); end
            rv_r = [r_opt / max([1, norm(optimValues.gradient, Inf)]), r_viol / r_violScale];
            rv_start(isnan(rv_start)) = rv_r(isnan(rv_start));   % the first iteration with a value is the start
            % each: 1 at its tolerance, log(r_ref/r)/log(r_ref/tol) above it (r_ref = max(start, r),
            % so a value above its start gives 0); NaN (not given) is left out by min
            rv_tol  = [o_fmc.OptimalityTolerance, o_fmc.ConstraintTolerance];
            rv_ref  = max(rv_start, rv_r);
            rv_part = log(rv_ref./rv_r) ./ log(rv_ref./rv_tol);
            rv_part(rv_r <= rv_tol) = 1;
            r_frac = max(min(rv_part), optimValues.iteration/o_fmc.MaxIterations);
            prog.update(min(max(r_frac, 0), 1), sprintf("fmincon: iteration %d, cost %.6g" + newline + ...
                "relative first-order optimality %.2e (tolerance %.1e), relative constraint violation %.2e (tolerance %.1e)", ...
                optimValues.iteration, optimValues.fval, rv_r(1), rv_tol(1), rv_r(2), rv_tol(2)));
        end
    end
end
