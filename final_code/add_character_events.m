function EEG = add_character_events(EEG, csv_file)

fprintf('\n=== Adding BOY / DOG / MOM events ===\n');

tbl = readtable(csv_file);

frame_col   = tbl.Var1;
time_sec    = tbl.Var2;
boy_prev    = tbl.Var4;
boy_next    = tbl.Var5;
dog_prev    = tbl.Var6;
dog_next    = tbl.Var7;
mom_prev    = tbl.Var8;
mom_next    = tbl.Var9;
comments    = tbl.Var10;
considered  = tbl.Var11;

Fs = EEG.srate;

% ---------------------------------------
% Find video start event ("S  1")
% ---------------------------------------
types = {EEG.event.type};
start_idx = find(strcmp(types,'S  1'),1);
if isempty(start_idx)
    error('Cannot find S  1 event in EEG.event');
end
start_latency = EEG.event(start_idx).latency;

% ================================
% Create a template event structure
% (Guaranteed field-match with EEG.event)
% ================================
event_fields = fieldnames(EEG.event);
blank_values = cell(size(event_fields));   % all empty
template = cell2struct(blank_values, event_fields, 1);

nRows = height(tbl);
added_count = 0;

% ============================
% MAIN LOOP
% ============================
for r = 1:nRows

    if considered(r)==0
        continue;
    end

    % compute event sample
    lat_sample = round(start_latency + time_sec(r)*Fs);
    if lat_sample < 1 || lat_sample > EEG.pnts
        continue;
    end

    % ---- BOY ----
    add_ev(sprintf('BOY_%d%d', boy_prev(r), boy_next(r)));

    % ---- DOG ----
    add_ev(sprintf('DOG_%d%d', dog_prev(r), dog_next(r)));

    % ---- MOM ----
    add_ev(sprintf('MOM_%d%d', mom_prev(r), mom_next(r)));

    % ---- COMPOSITE ----
    composite = sprintf('TR_B%d%d_D%d%d_M%d%d', ...
        boy_prev(r), boy_next(r), ...
        dog_prev(r), dog_next(r), ...
        mom_prev(r), mom_next(r));
    add_ev(composite);

    added_count = added_count + 4;
end

% Sort by latency
[~, idx] = sort([EEG.event.latency]);
EEG.event = EEG.event(idx);

EEG = eeg_checkset(EEG,'eventconsistency');

fprintf('Added %d character events.\n', added_count);

% ================================================
% ========== NESTED FUNCTION ======================
% ================================================
    function add_ev(ev_type)
        ev = template;                 % perfectly matched structure
        ev.type = ev_type;
        ev.latency = lat_sample;

        % fill optional fields if they exist
        if isfield(ev,'duration'),    ev.duration = 0; end
        if isfield(ev,'frame'),       ev.frame = frame_col(r); end
        if isfield(ev,'video_sec'),   ev.video_sec = time_sec(r); end
        if isfield(ev,'comment'),     ev.comment = comments{r}; end

        EEG.event(end+1) = ev;
    end

end
