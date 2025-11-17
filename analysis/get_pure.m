function pure_idx = get_pure(EEG, character)
    types_local = {EEG.event.type};
    lat_local   = [EEG.event.latency];
    pure_idx    = [];

    target = [character '_01'];
    all_idx = find(strcmp(types_local,target));

    for k = 1:numel(all_idx)
        i = all_idx(k);
        L = lat_local(i);

        these = {EEG.event(lat_local == L).type};

        switch character
            case 'BOY'
                dog01 = any(strcmp(these,'DOG_01'));
                mom01 = any(strcmp(these,'MOM_01'));
                if ~(dog01 || mom01)
                    pure_idx(end+1) = i;
                end
            case 'DOG'
                boy01 = any(strcmp(these,'BOY_01'));
                mom01 = any(strcmp(these,'MOM_01'));
                if ~(boy01 || mom01)
                    pure_idx(end+1) = i;
                end
            case 'MOM'
                boy01 = any(strcmp(these,'BOY_01'));
                dog01 = any(strcmp(these,'DOG_01'));
                if ~(boy01 || dog01)
                    pure_idx(end+1) = i;
                end
        end
    end
end
