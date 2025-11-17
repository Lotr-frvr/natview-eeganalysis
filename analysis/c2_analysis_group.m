%% c2_analysis_group.m
% Multi-subject epoching: create PURE_PERSON and CONTROL_NONSHOT, epoch and save
% - CONTROL_NONSHOT = S  5 events outside +-1.0 s of any TR_ event (Option A)
% - PURE_PERSON = any single-character pure reappearance (BOY_01 or DOG_01 or MOM_01)
%
% Edit 'subjects' and root paths as needed.

clear; clc;
eeglab; close all;

%% ---------------- USER SETTINGS ----------------
% subjects = {'sub-01','sub-02','sub-03','sub-04','sub-05','sub-06','sub-07','sub-08','sub-10','sub-12','sub-13','sub-14','sub-15','sub-16','sub-17','sub-18','sub-19','sub-20','sub-21','sub-22'};   % subjects 01-22 excluding 09 and 11
subjects = {'sub-12','sub-13','sub-14','sub-15','sub-16','sub-17','sub-18','sub-19','sub-20','sub-21','sub-22'};   % subjects 01-22 excluding 09 and 11

root_clean = '/home/hp/Desktop/natview-eeganalysis/preprocessed/all_subjects_step9/'; % input cleaned sets *_step9_cleaned_final.set
root_out = '/home/hp/Desktop/natview-eeganalysis/analysis/epochs/'; % output folder (per subject)
if ~exist(root_out,'dir'), mkdir(root_out); end

%% ---------------- EPOCH PARAMETERS ----------------
epoch_win = [-1.0 1.0];   % seconds
baseline_ms = [-500 -100];% ms
reject_amp = 120;         % microvolts
min_dist_from_TR_s = 1.0; % ±1.0 s exclusion around TR_ (Option A)

%% ---------------- PROCESS SUBJECTS ----------------
for s = 1:numel(subjects)
    subj = subjects{s};
    fprintf('\n================ Processing %s ================\n', subj);

    clean_file = fullfile(root_clean, sprintf('%s_step9_cleaned_final.set', subj));
    if ~exist(clean_file,'file')
        warning('Clean file missing for %s: %s. Skipping.', subj, clean_file);
        continue;
    end

    % load cleaned EEG
    EEG = pop_loadset('filename', clean_file);
    types = {EEG.event.type};
    lat   = [EEG.event.latency];

    % collect TR_ events
    isTR = cellfun(@(x) ischar(x) && startsWith(x,'TR_'), types);
    TR_types = types(isTR);
    TR_lat   = lat(isTR);

    % parsing helpers
    getCode = @(s,letter) regexp(s, [letter '(\d\d)'], 'tokens', 'once');

    % initialize lists
    PURE_BOY_lat = []; PURE_DOG_lat = []; PURE_MOM_lat = [];
    BOY00 = []; BOY11 = []; DOG00 = []; DOG11 = []; MOM00 = []; MOM11 = [];

    for i = 1:numel(TR_types)
        Btok = getCode(TR_types{i}, 'B'); Dtok = getCode(TR_types{i}, 'D'); Mtok = getCode(TR_types{i}, 'M');
        if isempty(Btok) || isempty(Dtok) || isempty(Mtok), continue; end
        B = Btok{1}; D = Dtok{1}; M = Mtok{1};
        tlat = TR_lat(i);

        % PURE definitions (one character 01, others not 01)
        if strcmp(B,'01') && ~strcmp(D,'01') && ~strcmp(M,'01')
            PURE_BOY_lat(end+1) = tlat;
        end
        if strcmp(D,'01') && ~strcmp(B,'01') && ~strcmp(M,'01')
            PURE_DOG_lat(end+1) = tlat;
        end
        if strcmp(M,'01') && ~strcmp(B,'01') && ~strcmp(D,'01')
            PURE_MOM_lat(end+1) = tlat;
        end

        % Controls by code
        if strcmp(B,'00'), BOY00(end+1) = tlat; end
        if strcmp(B,'11'), BOY11(end+1) = tlat; end
        if strcmp(D,'00'), DOG00(end+1) = tlat; end
        if strcmp(D,'11'), DOG11(end+1) = tlat; end
        if strcmp(M,'00'), MOM00(end+1) = tlat; end
        if strcmp(M,'11'), MOM11(end+1) = tlat; end
    end

    fprintf('Found PURE counts: BOY=%d DOG=%d MOM=%d\n', numel(PURE_BOY_lat), numel(PURE_DOG_lat), numel(PURE_MOM_lat));

    % Pooled PURE_PERSON latencies
    PURE_PERSON_lat = sort([PURE_BOY_lat(:); PURE_DOG_lat(:); PURE_MOM_lat(:)]);

    % Build CONTROL_NONSHOT from S  5 events sufficiently far from TR_
    % find S  5
    isS5 = cellfun(@(x) ischar(x) && strcmp(x,'S  5'), types);
    S5_lat = lat(isS5);
    samp_dist = round(min_dist_from_TR_s * EEG.srate);
    keep_mask = true(size(S5_lat));
    for ii = 1:numel(S5_lat)
        if any(abs(TR_lat - S5_lat(ii)) <= samp_dist)
            keep_mask(ii) = false;
        end
    end
    CONTROL_NONSHOT_lat = S5_lat(keep_mask);
    fprintf('S  5 total=%d -> CONTROL_NONSHOT kept=%d (min dist %.1fs)\n', numel(S5_lat), numel(CONTROL_NONSHOT_lat), min_dist_from_TR_s);

    % Add new marker events to EEG.event
    template = EEG.event(1);
    newEvents = [];

    addMarker = @(latencies,label) addMarker_local(latencies,label,template);

    newEvents = [newEvents, addMarker(PURE_BOY_lat,'PURE_BOY')];
    newEvents = [newEvents, addMarker(PURE_DOG_lat,'PURE_DOG')];
    newEvents = [newEvents, addMarker(PURE_MOM_lat,'PURE_MOM')];
    newEvents = [newEvents, addMarker(PURE_PERSON_lat,'PURE_PERSON')];

    newEvents = [newEvents, addMarker(BOY00,'BOY_00_EVT')];
    newEvents = [newEvents, addMarker(BOY11,'BOY_11_EVT')];

    newEvents = [newEvents, addMarker(DOG00,'DOG_00_EVT')];
    newEvents = [newEvents, addMarker(DOG11,'DOG_11_EVT')];

    newEvents = [newEvents, addMarker(MOM00,'MOM_00_EVT')];
    newEvents = [newEvents, addMarker(MOM11,'MOM_11_EVT')];

    newEvents = [newEvents, addMarker(CONTROL_NONSHOT_lat,'CONTROL_NONSHOT')];

    if ~isempty(newEvents)
        EEG.event = [EEG.event, newEvents];
    end
    EEG = eeg_checkset(EEG,'eventconsistency');

    % Remove boundary events (safe for epoching)
    bmask = cellfun(@(x) ischar(x) && strcmp(x,'boundary'), {EEG.event.type});
    if any(bmask)
        fprintf('Removing %d boundary events (subject %s)\n', sum(bmask), subj);
        EEG.event(bmask) = [];
        EEG = eeg_checkset(EEG,'eventconsistency');
    end

    % Create subject output directory
    subj_out = fullfile(root_out, subj);
    if ~exist(subj_out,'dir'), mkdir(subj_out); end

    % Conditions to epoch (includes PURE_PERSON and CONTROL_NONSHOT)
    conds = {
        'PURE_BOY',   'ep_PURE_BOY.set';
        'BOY_11_EVT', 'ep_BOY_11.set';
        'BOY_00_EVT', 'ep_BOY_00.set';
        'PURE_DOG',   'ep_PURE_DOG.set';
        'DOG_11_EVT', 'ep_DOG_11.set';
        'DOG_00_EVT', 'ep_DOG_00.set';
        'PURE_MOM',   'ep_PURE_MOM.set';
        'MOM_11_EVT', 'ep_MOM_11.set';
        'MOM_00_EVT', 'ep_MOM_00.set';
        'PURE_PERSON','ep_PURE_PERSON.set';
        'CONTROL_NONSHOT','ep_CONTROL_NONSHOT.set';
    };

    % Epoch & save each condition
    for c = 1:size(conds,1)
        evt = conds{c,1}; fname = conds{c,2};
        fprintf('\nEpoching %s ...\n', evt);
        try
            EEG_ep = pop_epoch(EEG, {evt}, epoch_win);
        catch ME
            fprintf('pop_epoch error for %s: %s\n', evt, ME.message);
            continue;
        end
        if isempty(EEG_ep) || EEG_ep.trials == 0
            fprintf('  No epochs found for %s -> skipping.\n', evt);
            continue;
        end
            % Check if baseline window exists in the epoch
            epoch_tmin = EEG_ep.xmin * 1000;  % in ms
            epoch_tmax = EEG_ep.xmax * 1000;

            baseline_start = baseline_ms(1);
            baseline_end   = baseline_ms(2);

            if baseline_start >= epoch_tmin && baseline_end <= epoch_tmax
                % Safe baseline correction
                EEG_ep = pop_rmbase(EEG_ep, baseline_ms);
            else
                warning('Baseline window [%d %d] ms exceeds epoch edges [%d %d]. Skipping baseline for this event.', ...
                        baseline_start, baseline_end, round(epoch_tmin), round(epoch_tmax));
            end

        % simple amplitude rejection + jointprob (same as earlier)
        EEG_ep = pop_eegthresh(EEG_ep,1,1:EEG_ep.nbchan, -reject_amp, reject_amp, epoch_win(1), epoch_win(2), 0, 1);
        EEG_ep = pop_jointprob(EEG_ep,1,1:EEG_ep.nbchan,3,3,0,1);

        if EEG_ep.trials == 0
            fprintf('  All epochs rejected for %s -> skipping save.\n', evt);
            continue;
        end

        % save
        pop_saveset(EEG_ep, 'filename', fname, 'filepath', subj_out);
        fprintf('  Saved %s (%d trials)\n', fullfile(subj_out,fname), EEG_ep.trials);
    end

end % subjects

fprintf('\nALL SUBJECTS PROCESSED. Epochs saved in %s\n', root_out);


%% ---------------- local helper ----------------
function evs = addMarker_local(latencies,label,template)
    evs = [];
    if isempty(latencies), return; end
    for k = 1:numel(latencies)
        e = template;
        e.type = label;
        e.latency = latencies(k);
        if isfield(e,'duration'), e.duration = 0; end
        if isfield(e,'urevent'), e.urevent = []; end
        evs = [evs, e];
    end
end
%% ============================================================