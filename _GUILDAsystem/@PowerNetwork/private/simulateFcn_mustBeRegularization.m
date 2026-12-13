function simulateFcn_mustBeRegularization(val)
% Validate Regularization of net.simulate: false, true, "false", "true" or "auto".
    arguments (Input)
        val  % Value to check (a scalar, by the arguments block).
    end
    if islogical(val)
        return
    end
    mustBeMember(string(val), ["false","true","auto"]);
end
