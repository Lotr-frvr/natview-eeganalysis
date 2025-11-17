%% Analyses done on The Present short film 

%% add eeglab and fmrib plugin
addpath('/home/hp/Desktop/natview-eeganalysis/code/');

fileNameSET = '~/Desktop/natview-eeganalysis/dataset/sub-01/ses-01/eeg/sub-01_ses-01_task-tp_run-01_eeg.set';
figDir = '~/Desktop/natview-eeganalysis/preprocessed/figs/sub-01/';
eeglab 

%% --- 0. Load raw ---
EEG0 = load_raw_set(fileNameSET);
save_eeg_plots(EEG0, figDir, '00_raw');

% --- 1. Gradient artifact removal ---
EEG1 = step1_gradient_removal(EEG0, figDir, 'tp');

% --- 2a. QRS detection (adds QRS events) ---
[EEG2a, QRSch] = step2a_qrs_detect(EEG1, figDir);
fprintf('QRS detected on channel: %s (index %d)\n', EEG2a.chanlocs(QRSch).labels, QRSch);

% --- 2b. Pulse artifact (BCG) removal ---
EEG2b = step2b_pulse_artifact(EEG2a, figDir);

%% --- 3. Downsample to 500 Hz ---
EEG3 = step3_downsample(EEG2b, figDir);

%% --- 4. Remove non-EEG (ECG/EOG) channels ---
EEG4 = step4_remove_noneeg(EEG3, figDir);
%% --- Save EEG Data ---
pop_saveset(EEG4, ...
    'filename', 'sub-01_ses-01_task-tp_run-01_eeg_step4.set', ...
    'filepath', '~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');


%% --- 5. Bandpass 0.3–50 Hz ---
EEG5 = step5_bandpass(EEG4, figDir);
%% --- Save EEG Data ---
 pop_saveset(EEG5, ...
        'filename', 'sub-01_ses-01_task-tp_run-01_eeg_step5.set', ...
        'filepath', '~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');


%% --- 6. Remove bad channels & artifacts ---
EEG6 = step6_bad_channels_artifacts(EEG5, figDir);
%% --- Save figures of bad channels ---
save_eeg_plots(EEG6, figDir, '06_bad_channels_artifacts');
pop_saveset(EEG6, ...
    'filename', 'sub-01_ses-01_task-tp_run-01_eeg_step6.set', ...
    'filepath', '~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');

%% --- Save EEG Data ---
pop_saveset(EEG6, ...
    'filename', 'sub-01_ses-01_task-tp_run-01_eeg_step6.set', ...
    'filepath', '~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');

%% --- 7. Re-reference to average ---
EEG7 = step7_reref(EEG6, figDir);
pop_saveset(EEG7, ...
    'filename', 'sub-01_ses-01_task-tp_run-01_eeg_step7.set', ...
    'filepath', '~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');

%% --- 8. ICA decomposition & ICLabel ---
EEG8 = step8_ica_iclabel(EEG7, figDir);
pop_saveset(EEG8, ...
    'filename', 'sub-01_ses-01_task-tp_run-01_eeg_step8.set', ...
    'filepath', '~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');


