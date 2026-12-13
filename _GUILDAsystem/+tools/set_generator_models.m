function set_generator_models(net, opt)
% Choose the generator model and the local controllers of the generators of a network.
%
% Used by the constructors of the bundled networks (network.IEEE9bus, network.IEEJ_EAST10,
% ...) after PowerNetwork.import(..., Initialize=false), on the controllers that the data
% (local_controller/) gives each synchronous generator (component.generator.*).
%
% Local controllers, role by role (AVR, PSS, Governor): a controller of the data stays when
% its key is in the option of its role; otherwise an AVR or governor becomes the Static one
% ("avr-static", "gov-static") and a PSS is removed. A role option that is not given keeps
% every controller of the data with LocalController=true, and none with
% LocalController=false (the default): only the Static AVR and governor remain. A PSS stays
% under the Static AVR when its AVR goes and the PSS is kept.
%
% Generator model: a generator of another model is replaced (Bus.replace_component with
% Controllers="keep") by the model `Generator`, with the dynamic parameters of the data. The
% model must be the same or simpler, in the order "gen-park", "gen-2axis", "gen-1axis",
% "gen-classical"; the target model takes the parameters it has (M and D included) and drops
% the others. "gen-classical" is a constant voltage behind the transient reactance:
% `Xd = Xq = Xd_p` of the data. Another order stops with
% GUILDA:set_generator_models:GeneratorModel. With "gen-classical", which has no field
% dynamics, a generator that keeps an AVR other than "avr-static" or a PSS stops with
% GUILDA:set_generator_models:ClassicalController; governors are allowed.
%
% <@Examples>
% ```matlab
% net = PowerNetwork.import(s_folder, Initialize=false);
% tools.set_generator_models(net, Generator="gen-1axis", LocalController=true, Governor="gov-LPT1");
% net.initialize();
% ```
%
% See also network.IEEJ_EAST10, Bus.replace_component, Component.add_local_controller
    arguments (Input)
        net                 (1,1) PowerNetwork  % Network whose generators are changed.
        opt.Generator       (1,1) string = ""   % Generator model key ("": each generator keeps its model).
        opt.LocalController (1,1) logical = false  % Whether a role option that is not given keeps the controllers of the data (true) or the Static one only (false).
        opt.AVR             (1,:) string        % Keys of the AVRs of the data to keep; the others become "avr-static".
        opt.PSS             (1,:) string        % Keys of the PSSs of the data to keep ("none": no PSS); the others are removed.
        opt.Governor        (1,:) string        % Keys of the governors of the data to keep; the others become "gov-static".
    end
    sv_order = ["gen-park", "gen-2axis", "gen-1axis", "gen-classical"];
    a_gen    = {};
    for b = 1:numel(net.a_Bus)
        for comp = reshape(net.a_Bus{b}.a_Component, 1, [])
            if isa(comp{1}, "component.generator.abstract")
                a_gen{end+1} = comp{1};    %#ok<AGROW>
            end
        end
    end

    % Local controllers (the Static ones are always kept)
    l_keep = @(s_opt, con) isempty(con) || ismember(con.key, ["avr-static", "gov-static"]) || ...
        (isfield(opt, s_opt) && ismember(con.key, opt.(s_opt))) || (~isfield(opt, s_opt) && opt.LocalController);
    for k = 1:numel(a_gen)
        gen = a_gen{k};
        avr = gen.avr;
        pss = gen.pss;
        if ~l_keep("AVR", avr)
            if ~isempty(pss) && l_keep("PSS", pss)
                % the PSS moves under the Static AVR (no ReplaceController warning, not even in
                % lastwarn: the data is changed on purpose)
                [s_lastmsg, s_lastid] = lastwarn();
                sct_warn  = warning("off", "GUILDA:Component:ReplaceController");
                c_restore = {onCleanup(@() warning(sct_warn)), onCleanup(@() lastwarn(s_lastmsg, s_lastid))};
                gen.add_local_controller("avr-static");
                clear c_restore
            else
                gen.remove_local_controller(avr.s_tag, RemoveNested=true);
                gen.add_local_controller("avr-static");
            end
        elseif ~l_keep("PSS", pss)
            gen.remove_local_controller(pss.s_tag);
        end
        gov = gen.governor;
        if ~l_keep("Governor", gov)
            gen.remove_local_controller(gov.s_tag);
            gen.add_local_controller("gov-static");
        end
    end

    % Generator model
    if opt.Generator == ""
        return
    end
    i_to = find(sv_order == opt.Generator, 1);
    for k = 1:numel(a_gen)
        gen    = a_gen{k};
        i_from = find(sv_order == gen.key, 1);
        if isempty(i_from) || isempty(i_to) || i_to < i_from
            error(msg("GUILDA:set_generator_models:GeneratorModel", char(gen.s_tag), char(gen.key), char(opt.Generator)))
        end
        if opt.Generator == "gen-classical" && ((~isempty(gen.avr) && gen.avr.key ~= "avr-static") || ~isempty(gen.pss))
            error(msg("GUILDA:set_generator_models:ClassicalController", char(gen.s_tag)))
        end
    end
    for k = 1:numel(a_gen)
        gen = a_gen{k};
        if gen.key == opt.Generator
            continue
        end
        tab = gen.tab_parameter.dynamics;
        if opt.Generator == "gen-classical"
            tab.Xd = tab.Xd_p;
            tab.Xq = tab.Xd_p;
        end
        gen.a_Bus.replace_component(gen.s_tag, opt.Generator, tab, Controllers="keep");
    end
end
