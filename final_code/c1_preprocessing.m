% ===============================================================
%        PREPROCESSING PIPELINE 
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
%     ADD CHARACTER EVENTS HERE 
% ===============================================================
csv_file = '/home/hp/Desktop/natview-eeganalysis/final_code/the_event_ids.csv';
EEG4 = add_character_events(EEG3, csv_file);

% Set reference event set (ONLY once!)
EEG_REF = EEG4;

pop_saveset(EEG4, 'filename','step3_charEvents.set', ...
                  'filepath','~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');

%% --- 4. Remove non-EEG channels ---
EEG5 = step4_remove_noneeg(EEG4, figDir);

if ~check_event_preservation(EEG_REF, EEG5, 'Step 4')
    EEG5 = restore_events(EEG5, csv_file, S1_latency_reference, Fs_reference);
end

pop_saveset(EEG5,'filename','step4.set', 'filepath','~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');


%% --- 5. Bandpass ---
EEG6 = step5_bandpass(EEG5, figDir);

if ~check_event_preservation(EEG_REF, EEG6, 'Step 5')
    EEG6 = restore_events(EEG6, csv_file, S1_latency_reference, Fs_reference);
end

pop_saveset(EEG6,'filename','step5.set', 'filepath','~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');


%% --- 6. Bad channels ---
EEG7 = step6_bad_channels_artifacts(EEG6, figDir);

if ~check_event_preservation(EEG_REF, EEG7, 'Step 6')
    EEG7 = restore_events(EEG7, csv_file, S1_latency_reference, Fs_reference);
end

pop_saveset(EEG7,'filename','step6.set', 'filepath','~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');


%% --- 7. Re-reference ---
EEG8 = step7_reref(EEG7, figDir);

if ~check_event_preservation(EEG_REF, EEG8, 'Step 7')
    EEG8 = restore_events(EEG8, csv_file, S1_latency_reference, Fs_reference);
end

pop_saveset(EEG8,'filename','step7.set','filepath','~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');


%% --- 8. ICA + ICLabel ---
EEG9 = step8_ica_iclabel(EEG8, figDir);

if ~check_event_preservation(EEG_REF, EEG9, 'Step 8')
    EEG9 = restore_events(EEG9, csv_file, S1_latency_reference, Fs_reference);
end

pop_saveset(EEG9,'filename','step8.set','filepath','~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');


%% --- 9. Auto remove artifact ICs ---
EEG_clean = auto_ic_removal(EEG9);

if ~check_event_preservation(EEG_REF, EEG_clean, 'Step 9')
    EEG_clean = restore_events(EEG_clean, csv_file, S1_latency_reference, Fs_reference);
end

pop_saveset(EEG_clean,'filename','step9_cleaned_final.set',...
             'filepath','~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');

fprintf('\n==== PIPELINE COMPLETE : EVENTS PRESERVED ====\n');
