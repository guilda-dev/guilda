function cv_lambda = get_design_eigenvalue(obj)
% Get the closed-loop eigenvalues of the design model.
%
% Returns eig(A - B*K) of the design model sys_design (the component connected to the
% infinite bus V0, see Equations) with the gain K, as designed by the last
% net.initialize: the eigenvalues the LQR gives the component alone. They are sorted by
% the real part, the largest (the least stable) first. Before net.initialize designs K
% it stops with GUILDA:local_LQR:NotDesigned.
%
% <@Examples>
% ```matlab
% net = network.IEEE9bus(LocalController=false);
% con = net.a_Bus{1}.a_Component{1}.add_local_controller("local-LQR");
% net.initialize;
% lambda = con.get_design_eigenvalue();   % eig(sys_design.A - sys_design.B*K)
% max(real(lambda))                       % decay of the slowest closed-loop mode
% ```
%
% See also controller.local_LQR, controller.pss.Retrofit.get_design_eigenvalue
    arguments (Input)
        obj
    end
    arguments (Output)
        cv_lambda (:,1) double  % [1/s] Closed-loop eigenvalues of the design model (complex column).
    end
    if isempty(obj.sys_design) || isempty(obj.K)
        error(msg("GUILDA:local_LQR:NotDesigned", obj.s_tag))
    end
    cv_lambda = eig(obj.sys_design.A - obj.sys_design.B * obj.K);
    [~, iv] = sort(real(cv_lambda), "descend");
    cv_lambda = cv_lambda(iv);
end
