addpath('/home/hp/MATLAB/toolboxes/eeglab/');
% add eeglab and fmrib plugin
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

%% --- 5. Bandpass 0.3–50 Hz ---
EEG5 = step5_bandpass(EEG4, figDir);

%% --- 6. Remove bad channels & artifacts---
EEG6 = step6_bad_channels_artifacts(EEG5, figDir);

%% --- 7. Re-reference to average ---
EEG7 = step7_reref(EEG6, figDir);

%% --- 8. ICA decomposition & ICLabel ---
EEG8 = step8_ica_iclabel(EEG7, figDir);

%% --- 9. Epoch by timestamps ---
epoch_outdir = fullfile(figDir, 'epochs');
% create output dir
if ~exist(epoch_outdir, 'dir'), mkdir(epoch_outdir); end

window = [-1 1]; % 1 sec before and after event
epochList = step9_epoch(EEG8, epoch_outdir, [], window);

fprintf('Epoching complete. %d epochs generated.\n', numel(epochList));


%% --- 10. Baseline correction of epochs ---
baseline_outdir = fullfile(figDir, 'baseline_corrected');
if ~exist(baseline_outdir, 'dir'), mkdir(baseline_outdir); end
epochList_bc = step10_baseline_corr(epochList, EEG8, baseline_outdir, 'full');
print('Baseline Done')

