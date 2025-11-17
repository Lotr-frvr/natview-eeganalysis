%% ============================================================
%   RE-IDENTIFICATION ANALYSIS: EVENT SUMMARY + EPOCHING
%   Works on cleaned data: step9_cleaned_final.set
% ============================================================

clear; clc;

%% === Load cleaned EEG ===
EEG = pop_loadset(...
    'filename','step9_cleaned_final.set', ...
    'filepath', '/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');

fprintf('\nLoaded EEG: %d channels, %.1f Hz, %d events\n', ...
    EEG.nbchan, EEG.srate, numel(EEG.event));

types = {EEG.event.type};
lat   = [EEG.event.latency];   % sample positions


%% ============================================================
%   1. PRINT ALL EVENT TYPES
% ============================================================
fprintf('\n=== ALL EVENT TYPES PRESENT IN EEG ===\n');
disp(unique(types)')


%% ============================================================
%   2. FIND TRANSITIONS FOR BOY / DOG / MOM
% ============================================================
fprintf('\n=== FINDING CHARACTER TRANSITIONS ===\n');

% ANY reappearances (0→1)
boy_any = find(strcmp(types,'BOY_01'));
dog_any = find(strcmp(types,'DOG_01'));
mom_any = find(strcmp(types,'MOM_01'));

fprintf('BOY ANY (0→1): %d\n', numel(boy_any));
fprintf('DOG ANY (0→1): %d\n', numel(dog_any));
fprintf('MOM ANY (0→1): %d\n', numel(mom_any));


%% ============================================================
%   3. PURE REAPPEARANCE FUNCTION
%       PURE = Target = 0→1 AND others do NOT do 0→1
% ============================================================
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

        % target-specific rules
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

% Compute PURE indices
boy_pure = get_pure(EEG,'BOY');
dog_pure = get_pure(EEG,'DOG');
mom_pure = get_pure(EEG,'MOM');


%% ============================================================
%   4. CONTROL CONDITIONS (00, 11, 10)
% ============================================================
boy_00 = find(strcmp(types,'BOY_00'));
boy_11 = find(strcmp(types,'BOY_11'));
boy_10 = find(strcmp(types,'BOY_10'));

dog_00 = find(strcmp(types,'DOG_00'));
dog_11 = find(strcmp(types,'DOG_11'));
dog_10 = find(strcmp(types,'DOG_10'));

mom_00 = find(strcmp(types,'MOM_00'));
mom_11 = find(strcmp(types,'MOM_11'));
mom_10 = find(strcmp(types,'MOM_10'));


%% ============================================================
%   5. PRINT SUMMARY TABLE
% ============================================================
fprintf('\n================== SUMMARY ==================\n');
fprintf('BOY: ANY = %d | PURE = %d | 00 = %d | 11 = %d | 10 = %d\n', ...
    numel(boy_any), numel(boy_pure), numel(boy_00), numel(boy_11), numel(boy_10));
fprintf('DOG: ANY = %d | PURE = %d | 00 = %d | 11 = %d | 10 = %d\n', ...
    numel(dog_any), numel(dog_pure), numel(dog_00), numel(dog_11), numel(dog_10));
fprintf('MOM: ANY = %d | PURE = %d | 00 = %d | 11 = %d | 10 = %d\n', ...
    numel(mom_any), numel(mom_pure), numel(mom_00), numel(mom_11), numel(mom_10));
fprintf('================================================\n');


%% ============================================================
%   6. EPOCHING PARAMETERS
% ============================================================
epoch_win = [-0.5 1.0];                  % window around event
baseline_ms = [-200 -100];               % baseline INSIDE epoch
reject_amp = 120;                        % microvolt threshold
outdir = fullfile(getenv('HOME'),'Desktop','natview-eeganalysis','epochs');
if ~exist(outdir,'dir'), mkdir(outdir); end


%% ============================================================
%   7. EPOCH A CHARACTER (example: BOY PURE)
% ============================================================
fprintf('\n========== EPOCHING BOY (PURE) ==========\n');
fprintf('PURE BOY_01 trials = %d\n', numel(boy_pure));

if isempty(boy_pure)
    warning('No PURE BOY_01 trials. Consider ANY instead.');
else
    EEG_boy = pop_epoch(EEG, {'BOY_01'}, epoch_win, ...
                'eventindices', num2cell(boy_pure));   % use only PURE events

    EEG_boy = pop_rmbase(EEG_boy, baseline_ms);

    % Artifact rejection
    EEG_boy2 = pop_eegthresh(EEG_boy,1,1:EEG_boy.nbchan, ...
                -reject_amp, reject_amp, EEG_boy.xmin, EEG_boy.xmax, 0,1);
    EEG_boy2 = pop_jointprob(EEG_boy2,1,1:EEG_boy2.nbchan,3,3,0,1);

    fprintf('Epochs kept (PURE BOY): %d / %d\n', EEG_boy2.trials, EEG_boy.trials);

    pop_saveset(EEG_boy2, 'filename','ep_BOY_PURE.set','filepath',outdir);
end


%% ============================================================
%   8. EPOCH ANY (BOY ANY)
% ============================================================
fprintf('\n========== EPOCHING BOY (ANY) ==========\n');
fprintf('ANY BOY_01 trials = %d\n', numel(boy_any));

EEG_boyA = pop_epoch(EEG, {'BOY_01'}, epoch_win);
EEG_boyA = pop_rmbase(EEG_boyA, baseline_ms);

EEG_boyA2 = pop_eegthresh(EEG_boyA,1,1:EEG_boyA.nbchan, ...
                -reject_amp, reject_amp, EEG_boyA.xmin, EEG_boyA.xmax, 0,1);
EEG_boyA2 = pop_jointprob(EEG_boyA2,1,1:EEG_boyA2.nbchan,3,3,0,1);

fprintf('Epochs kept (ANY BOY): %d / %d\n', EEG_boyA2.trials, EEG_boyA.trials);

pop_saveset(EEG_boyA2, 'filename','ep_BOY_ANY.set','filepath',outdir);


%% ============================================================
%   Repeat DOG / MOM similarly (copy/paste change name)
% ============================================================

fprintf('\n=== DONE: ALL EVENTS PRINTED, PURE/ANY IDENTIFIED, EPOCHING DONE ===\n');
