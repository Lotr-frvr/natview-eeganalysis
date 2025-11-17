% ===============================================================
%        PREPROCESSING PIPELINE (SAFE - FINAL RESTORE)
% ===============================================================
addpath('/home/hp/Desktop/natview-eeganalysis/code/');

fileNameSET = '~/Desktop/natview-eeganalysis/dataset/sub-01/ses-01/eeg/sub-01_ses-01_task-tp_run-01_eeg.set';
figDir = '~/Desktop/natview-eeganalysis/preprocessed/figs/sub-01/';

eeglab;

%% --- 0. Load raw ---
EEG0 = load_raw_set(fileNameSET);
save_eeg_plots(EEG0, figDir, '00_raw');

%% --- 1. Gradient artifact removal ---
EEG1 = step1_gradient_removal(EEG0, figDir, 'tp');

%% --- 2a. QRS detection ---
[EEG2a, QRSch] = step2a_qrs_detect(EEG1, figDir);
fprintf('QRS channel: %s\n', EEG2a.chanlocs(QRSch).labels);

%% --- 2b. Pulse artifact removal ---
EEG2b = step2b_pulse_artifact(EEG2a, figDir);

%% --- 3. Downsample (500 Hz recommended) ---
EEG3 = step3_downsample(EEG2b, figDir);

% -------------------------------------------------
% STORE S1 LATENCY (PERMANENT)
% -------------------------------------------------
types3 = {EEG3.event.type};
idx_S1 = find(strcmp(types3, 'S  1'), 1);
if isempty(idx_S1)
    error('S  1 not found in EEG3 (downsampled). Cannot continue.');
end
S1_latency_reference = EEG3.event(idx_S1).latency;
Fs_reference = EEG3.srate;
fprintf('Stored S1 latency = %d samples, Fs = %.1f Hz\n', ...
    S1_latency_reference, Fs_reference);

% ===============================================================
%     ADD CHARACTER EVENTS HERE (this is the canonical place)
% ===============================================================
csv_file = '/home/hp/Desktop/natview-eeganalysis/final_code/the_event_ids.csv';
EEG4 = add_character_events(EEG3, csv_file);   % adds BOY/DOG/MOM/TR events

% create a canonical reference list of character/tr events right now
types_ref = {EEG4.event.type};
EEG_REF_CHAR = types_ref(startsWith(types_ref, {'BOY_','DOG_','MOM_','TR_'}));
EEG_REF_CHAR = sort(EEG_REF_CHAR); % sorted for stable comparisons

% Save snapshot (optional)
pop_saveset(EEG4, 'filename','step3_charEvents.set', ...
                  'filepath','~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');

%% --- 4. Remove non-EEG channels ---
EEG5 = step4_remove_noneeg(EEG4, figDir);

% strict check but DO NOT attempt to restore mid-pipeline; just warn
if ~check_event_preservation(EEG4, EEG5, 'Step 4')
    warning('[Pipeline] Event set changed at Step 4. Please inspect step4.set and logs.');
end

pop_saveset(EEG5,'filename','step4.set', 'filepath','~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');

%% --- 5. Bandpass ---
EEG6 = step5_bandpass(EEG5, figDir);
if ~check_event_preservation(EEG4, EEG6, 'Step 5')
    warning('[Pipeline] Event set changed at Step 5. Continuing; final restore will reinsert events.');
end
pop_saveset(EEG6,'filename','step5.set', 'filepath','~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');

%% --- 6. Bad channels & interpolate (automated) ---
EEG7 = step6_bad_channels_artifacts(EEG6, figDir);
if ~check_event_preservation(EEG4, EEG7, 'Step 6')
    warning('[Pipeline] Event set changed at Step 6. Continuing; final restore will reinsert events.');
end
pop_saveset(EEG7,'filename','step6.set', 'filepath','~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');

%% --- 7. Re-reference ---
EEG8 = step7_reref(EEG7, figDir);
if ~check_event_preservation(EEG4, EEG8, 'Step 7')
    warning('[Pipeline] Event set changed at Step 7. Continuing; final restore will reinsert events.');
end
pop_saveset(EEG8,'filename','step7.set','filepath','~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');

%% --- 8. ICA + ICLabel (compute ICA) ---
EEG9 = step8_ica_iclabel(EEG8, figDir);
if ~check_event_preservation(EEG4, EEG9, 'Step 8')
    warning('[Pipeline] Event set changed at Step 8. Continuing; final restore will reinsert events.');
end
pop_saveset(EEG9,'filename','step8.set','filepath','~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');

%% --- 9. Auto remove artifact ICs (reconstruct cleaned continuous data) ---
EEG_clean = auto_ic_removal(EEG9);
% Save intermediate cleaned file BEFORE restore
pop_saveset(EEG_clean,'filename','step9_cleaned_pre_restore.set',...
             'filepath','~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');

%% === FINAL RESTORE STEP (ONLY ONCE) ===
EEG_final = restore_events(EEG_clean, csv_file, S1_latency_reference, Fs_reference);
EEG_final = eeg_checkset(EEG_final, 'eventconsistency');

% Save final restored file
pop_saveset(EEG_final,'filename','step9_cleaned_final.set',...
             'filepath','~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');

%% === POST-RESTORE VERIFICATION (exact identity check) ===
types_final = {EEG_final.event.type};
final_char = types_final(startsWith(types_final, {'BOY_','DOG_','MOM_','TR_'}));
final_char = sort(final_char);

if isequal(EEG_REF_CHAR, final_char)
    fprintf('\n[Pipeline] SUCCESS: All character/TR events restored and match reference (n=%d).\n', numel(final_char));
else
    fprintf('\n[Pipeline] ERROR: Restored character/TR events DO NOT match reference.\n');
    fprintf('Reference unique events: %d | Restored unique events: %d\n', numel(unique(EEG_REF_CHAR)), numel(unique(final_char)));
    % show differences for debugging
    missingFromFinal = setdiff(EEG_REF_CHAR, final_char);
    extraInFinal    = setdiff(final_char, EEG_REF_CHAR);
    if ~isempty(missingFromFinal)
        fprintf('MISSING in final:\n'); disp(missingFromFinal');
    end
    if ~isempty(extraInFinal)
        fprintf('EXTRA in final:\n'); disp(extraInFinal');
    end
    error('Event restoration failed: investigate missing/extra events above.');
end

fprintf('\n==== PIPELINE COMPLETE : EVENTS RESTORED AT END ====\n');
