function set_circuit(obj, n)
% Set the number of parallel circuits, keeping the values of one circuit.
%
% R, X and C of tab_parameter.dynamics are the values of all circuits together. set_circuit
% keeps the R, X and C of one circuit and changes their number from n_old to n: R and X are
% multiplied by n_old/n and C by n/n_old, in one edit of the dynamics table. The closed
% admittance matrix thus becomes n/n_old times the old one. To keep the values of all
% circuits together and change only the number, write tab_parameter.dynamics.circuit
% instead.
%
% <@Examples>
% ```matlab
% net = network.IEEE9bus();
% br  = net.a_Branch{1};      % 2 circuits
% br.set_circuit(3);          % one more circuit of the same line: R, X times 2/3, C times 3/2
% br.tab_parameter.dynamics.circuit = 1;   % one circuit with the values of all three together
% ```
%
% See also PowerNetwork.add_branch, Branch.get_admittance_matrix
    arguments (Input)
        obj
        n (1,1) double {mustBeInteger, mustBePositive}  % Number of parallel circuits.
    end
    tab = obj.tab_parameter.dynamics;
    r_ratio = tab.circuit / n;
    tab.R = tab.R * r_ratio;
    tab.X = tab.X * r_ratio;
    tab.C = tab.C / r_ratio;
    tab.circuit = n;
    obj.tab_parameter.dynamics = tab;
end
