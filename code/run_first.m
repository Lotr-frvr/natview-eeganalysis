addpath('/home/hp/MATLAB/toolboxes/eeglab/');
% add eeglab and fmrib plugin
addpath('/home/hp/Desktop/natview-eeganalysis/code/');

fileNameSET = '~/Desktop/natview-eeganalysis/dataset/sub-01/ses-01/eeg/sub-01_ses-01_task-tp_run-01_eeg.set';
figDir = '~/Desktop/natview-eeganalysis/preprocessed/figs/sub-01/';
eeglab 

% --- 0. Load raw ---
EEG0 = load_raw_set(fileNameSET);
save_eeg_plots(EEG0, figDir, '00_raw');

% --- 1. Gradient artifact removal ---
EEG1 = step1_gradient_removal(EEG0, figDir, 'task-dme');

% --- 2a. QRS detection (adds QRS events) ---
[EEG2a, QRSch] = step2a_qrs_detect(EEG1, figDir);
fprintf('QRS detected on channel: %s (index %d)\n', EEG2a.chanlocs(QRSch).labels, QRSch);

% --- 2b. Pulse artifact (BCG) removal ---
EEG2b = step2b_pulse_artifact(EEG2a, figDir);

% --- 3. Downsample to 250 Hz ---
EEG3 = step3_downsample(EEG2b, figDir);

% --- 4. Remove non-EEG (ECG/EOG) channels ---
EEG4 = step4_remove_noneeg(EEG3, figDir);

% --- 5. Bandpass 0.3–50 Hz ---
EEG5 = step5_bandpass(EEG4, figDir);

% --- 6. Remove bad channels ---
EEG6 = step6_bad_channels(EEG5, figDir);

% --- 7. ASR burst clean ---
EEG7 = step7_asr(EEG6, figDir);

% --- 8. Average reference ---
EEG8 = step8_reref(EEG7, figDir);

% --- 9. ICA + ICLabel (remove eye/muscle ICs ≥ 0.8) ---
EEG9 = step9_ica_iclabel(EEG8, figDir);

% At this point, you’ve only saved FIGURES (before/after per step) in figDir.
% No intermediate .set files were saved.