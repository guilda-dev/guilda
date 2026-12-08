function cv_lambda = get_design_eigenvalue(obj)
% Get the closed-loop eigenvalues of the design model.
%
% Returns eig(A - B*K) of the design model sys_design (ss(E\A_d, E\B, I, 0): the
% generator alone, see Equations) with the gain K, as designed by the last
% net.initialize: eig(E\(A_d - B K)), the eigenvalues of the error e = x - hat_x, which
% the linearized network has in addition to its eigenvalues without the controller. They
% are sorted by the real part, the largest (the least stable) first. Before
% net.initialize designs K it stops with GUILDA:Retrofit:NotDesigned.
%
% <@Examples>
% ```matlab
% net = network.IEEE9bus(LocalController=true);
% gen = net.a_Bus{2}.a_Component{1};
% gen.remove_local_controller(gen.avr.s_tag, RemoveNested=true);
% gen.add_local_controller("avr-static");
% con = gen.add_local_controller("pss-retrofit", parameter=struct(R=0.01));
% net.initialize;
% lambda = con.get_design_eigenvalue();   % eig(sys_design.A - sys_design.B*K)
% ```
%
% See also controller.pss.Retrofit, controller.local_LQR.get_design_eigenvalue
    arguments (Input)
        obj
    end
    arguments (Output)
        cv_lambda (:,1) double  % [1/s] Closed-loop eigenvalues of the design model (complex column).
    end
    if isempty(obj.sys_design) || isempty(obj.K)
        error(msg("GUILDA:Retrofit:NotDesigned", obj.s_tag))
    end
    cv_lambda = eig(obj.sys_design.A - obj.sys_design.B * obj.K);
    [~, iv] = sort(real(cv_lambda), "descend");
    cv_lambda = cv_lambda(iv);
end
