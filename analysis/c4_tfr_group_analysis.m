%% c4_tfr_analysis_complete.m
% Complete TFR pipeline for BioSemi64
% PURE_PERSON vs CONTROL_NONSHOT
% Includes: computation, statistics, and ALL ROI visualizations
% Memory-efficient version
% Requires EEGLAB + FieldTrip

clear; clc; close all;
fprintf('========================================\n');
fprintf('COMPLETE TFR PIPELINE START: %s\n', datestr(now));
fprintf('========================================\n\n');

%% ================= USER SETTINGS =================
subjects = {'sub-01','sub-02','sub-04','sub-05','sub-06','sub-07','sub-08','sub-10',...
            'sub-12','sub-13','sub-14','sub-15','sub-16','sub-17','sub-18','sub-19',...
            'sub-20','sub-21','sub-22'};

root_epochs = '/home/hp/Desktop/natview-eeganalysis/analysis/epochs/';
tfr_out = fullfile(root_epochs, 'tfr_results');
subject_out = fullfile(tfr_out,'subjects');
if ~exist(tfr_out,'dir'), mkdir(tfr_out); end
if ~exist(subject_out,'dir'), mkdir(subject_out); end

% TFR params
cfg_tfr = [];
cfg_tfr.method = 'wavelet';
cfg_tfr.output = 'pow';
cfg_tfr.foi = 2:1:50;       
cfg_tfr.toi = -0.8:0.02:1;  
cfg_tfr.width = 5;          
cfg_tfr.keeptrials = 'no';   % Average immediately to save memory
cfg_tfr.pad = 'nextpow2';

% Baseline (relative change)
baseline_window = [-0.5 -0.1];

% Bands
freq_bands = struct('delta',[1 4],'theta',[4 8],'alpha',[8 13],'beta',[13 30],'gamma',[30 50]);

% ROIs
ROIs = struct();
ROIs.occipital = {'O1','O2','Oz','POz','PO3','PO4','PO7','PO8'};
ROIs.parietal = {'Pz','P3','P4','P7','P8','CPz','CP3','CP4'};
ROIs.frontal = {'Fz','F3','F4','F7','F8','FC3','FC4','FCz'};
ROIs.prefrontal = {'AF3','AF4','FP1','FP2','AFz'};

% Colors
colors = struct('pure',[0.2 0.5 0.8],'ctrl',[0.9 0.4 0.1],'diff',[0.5 0.2 0.6]);

%% ================= TOOLBOX INIT =================
try
    addpath('/home/hp/Fieldtrip');
    ft_defaults;
    fprintf('✓ FieldTrip initialized\n');
catch ME
    error('Failed to initialize FieldTrip: %s', ME.message);
end

try
    eeglab nogui;
    fprintf('✓ EEGLAB initialized\n');
catch ME
    error('Failed to initialize EEGLAB: %s', ME.message);
end

%% ================= SENSOR / LAYOUT =================
elec = [];
layout = [];
try
    elec = ft_read_sens('standard_1020.elc');
    cfgL = [];
    cfgL.elec = elec;
    layout = ft_prepare_layout(cfgL);
    fprintf('✓ Using standard_1020 layout\n');
catch
    try
        cfgL = [];
        cfgL.layout = 'biosemi64.lay';
        layout = ft_prepare_layout(cfgL);
        elec.label = layout.label;
        elec.chanpos = layout.pos;
        elec.elecpos = layout.pos;
        elec.unit = 'm';
        fprintf('✓ Using biosemi64 layout (fallback)\n');
    catch
        warning('Could not load electrode layout. Will proceed without spatial info.');
    end
end

%% ================= PER-SUBJECT LOOP =================
fprintf('\n========================================\n');
fprintf('STEP 1: COMPUTING SUBJECT-LEVEL TFRs\n');
fprintf('========================================\n\n');

good_subjects = {};
failed_subjects = {};
trial_counts = struct('pure',[],'ctrl',[]);

for s = 1:numel(subjects)
    subj = subjects{s};
    subj_dir = fullfile(root_epochs, subj);
    pure_set = fullfile(subj_dir,'ep_PURE_PERSON.set');
    ctrl_set = fullfile(subj_dir,'ep_CONTROL_NONSHOT.set');
    subj_save = fullfile(subject_out, [subj '_TFR_avg.mat']);
    
    fprintf('[%d/%d] %s: ', s, numel(subjects), subj);
    
    % Check if already computed
    if exist(subj_save,'file')
        try
            tmp = load(subj_save,'freq_pure_avg','freq_ctrl_avg','n_trials_pure','n_trials_ctrl');
            good_subjects{end+1} = subj;
            trial_counts.pure(end+1) = tmp.n_trials_pure;
            trial_counts.ctrl(end+1) = tmp.n_trials_ctrl;
            fprintf('Already computed ✓\n');
            clear tmp
            continue;
        catch
            fprintf('Existing file corrupted, recomputing...\n');
        end
    end
    
    % Check files exist
    if ~exist(pure_set,'file') || ~exist(ctrl_set,'file')
        fprintf('MISSING FILES ✗\n');
        failed_subjects{end+1} = subj;
        continue;
    end
    
    try
        % Load EEGLAB data
        fprintf('Loading...');
        EEG_p = pop_loadset('filename','ep_PURE_PERSON.set','filepath',subj_dir);
        EEG_c = pop_loadset('filename','ep_CONTROL_NONSHOT.set','filepath',subj_dir);
        n_trials_pure = EEG_p.trials;
        n_trials_ctrl = EEG_c.trials;
        fprintf(' %d/%d trials...', n_trials_pure, n_trials_ctrl);
        
        % Convert to FieldTrip
        ft_p = eeglab2fieldtrip(EEG_p, 'preprocessing', 'none');
        ft_c = eeglab2fieldtrip(EEG_c, 'preprocessing', 'none');
        
        % Clean up
        if isfield(ft_p,'cfg'), ft_p = rmfield(ft_p,'cfg'); end
        if isfield(ft_c,'cfg'), ft_c = rmfield(ft_c,'cfg'); end
        
        % Uppercase labels
        ft_p.label = upper(ft_p.label);
        ft_c.label = upper(ft_c.label);
        
        % Remove non-EEG channels
        cfg_sel = [];
        cfg_sel.channel = {'all', '-EOG*', '-ECG*', '-*AUX*', '-VEOG', '-HEOG', '-Status'};
        ft_p = ft_selectdata(cfg_sel, ft_p);
        ft_c = ft_selectdata(cfg_sel, ft_c);
        
        fprintf(' %d ch...', numel(ft_p.label));
        
        % Compute TFR (already averaged across trials!)
        fprintf(' TFR...');
        freq_pure_avg = ft_freqanalysis(cfg_tfr, ft_p);
        freq_ctrl_avg = ft_freqanalysis(cfg_tfr, ft_c);
        
        % Baseline correction
        cfg_bl = [];
        cfg_bl.baseline = baseline_window;
        cfg_bl.baselinetype = 'relchange';
        cfg_bl.parameter = 'powspctrm';
        freq_pure_avg = ft_freqbaseline(cfg_bl, freq_pure_avg);
        freq_ctrl_avg = ft_freqbaseline(cfg_bl, freq_ctrl_avg);
        
        % Save
        save(subj_save, 'freq_pure_avg', 'freq_ctrl_avg', 'n_trials_pure', 'n_trials_ctrl', '-v7.3');
        
        % Bookkeeping
        good_subjects{end+1} = subj;
        trial_counts.pure(end+1) = n_trials_pure;
        trial_counts.ctrl(end+1) = n_trials_ctrl;
        fprintf(' Saved ✓\n');
        
        % Clear large variables to free memory
        clear EEG_p EEG_c ft_p ft_c freq_pure_avg freq_ctrl_avg
        
    catch ME
        fprintf(' FAILED: %s ✗\n', ME.message);
        failed_subjects{end+1} = subj;
    end
end

%% ============ LOAD GROUP DATA ============
fprintf('\n========================================\n');
fprintf('STEP 2: LOADING GROUP DATA\n');
fprintf('========================================\n\n');

nsub = numel(good_subjects);
fprintf('Subjects included: %d\n', nsub);

if nsub < 3
    error('Insufficient subjects (n=%d). Need at least 3.', nsub);
end

% Load all averaged TFRs
freq_pure_avg = cell(1,nsub);
freq_ctrl_avg = cell(1,nsub);

fprintf('Loading averaged TFR data...\n');
for i = 1:nsub
    tmp = load(fullfile(subject_out, [good_subjects{i} '_TFR_avg.mat']), ...
               'freq_pure_avg','freq_ctrl_avg');
    freq_pure_avg{i} = tmp.freq_pure_avg;
    freq_ctrl_avg{i} = tmp.freq_ctrl_avg;
    freq_pure_avg{i}.label = upper(freq_pure_avg{i}.label);
    freq_ctrl_avg{i}.label = upper(freq_ctrl_avg{i}.label);
    fprintf('  [%d/%d] %s\n', i, nsub, good_subjects{i});
    clear tmp
end

% Validate consistency
fprintf('Validating...');
ref_freq = freq_pure_avg{1}.freq;
ref_time = freq_pure_avg{1}.time;
for i = 2:nsub
    if max(abs(freq_pure_avg{i}.freq - ref_freq)) > 1e-6
        error('Subject %s: frequency mismatch', good_subjects{i});
    end
    if max(abs(freq_pure_avg{i}.time - ref_time)) > 1e-6
        error('Subject %s: time mismatch', good_subjects{i});
    end
end
fprintf(' ✓\n');

%% ============ GRAND AVERAGES ============
fprintf('\n========================================\n');
fprintf('STEP 3: COMPUTING GRAND AVERAGES\n');
fprintf('========================================\n\n');

cfg_ga = [];
cfg_ga.keepindividual = 'no';
cfg_ga.parameter = 'powspctrm';

GA_freq_pure = ft_freqgrandaverage(cfg_ga, freq_pure_avg{:});
GA_freq_ctrl = ft_freqgrandaverage(cfg_ga, freq_ctrl_avg{:});
GA_freq_diff = GA_freq_pure;
GA_freq_diff.powspctrm = GA_freq_pure.powspctrm - GA_freq_ctrl.powspctrm;

save(fullfile(tfr_out,'TFR_data_grand.mat'),'GA_freq_pure','GA_freq_ctrl','GA_freq_diff','-v7.3');
fprintf('✓ Grand averages saved\n');

%% ============ BASIC STATISTICS ============
fprintf('\n========================================\n');
fprintf('STEP 4: COMPUTING STATISTICS\n');
fprintf('========================================\n\n');

% Find common channels across all subjects
common_labels = freq_pure_avg{1}.label;
for i = 2:nsub
    common_labels = intersect(common_labels, freq_pure_avg{i}.label, 'stable');
end
fprintf('Using %d common channels across all subjects\n', numel(common_labels));

% Get individual power values for statistics
pow_pure_all = zeros(nsub, numel(common_labels), numel(GA_freq_pure.freq), numel(GA_freq_pure.time));
pow_ctrl_all = zeros(nsub, numel(common_labels), numel(GA_freq_ctrl.freq), numel(GA_freq_ctrl.time));

for i = 1:nsub
    [~, idx_pure] = ismember(common_labels, freq_pure_avg{i}.label);
    [~, idx_ctrl] = ismember(common_labels, freq_ctrl_avg{i}.label);
    pow_pure_all(i,:,:,:) = freq_pure_avg{i}.powspctrm(idx_pure,:,:);
    pow_ctrl_all(i,:,:,:) = freq_ctrl_avg{i}.powspctrm(idx_ctrl,:,:);
end

% Paired t-test at each point
[h, p_vals, ~, stats] = ttest(pow_pure_all, pow_ctrl_all, 'dim', 1);
t_vals = squeeze(stats.tstat);

% FDR correction
p_vals_flat = p_vals(:);
[~, ~, ~, p_fdr] = fdr_bh(p_vals_flat, 0.05, 'pdep');
p_fdr_matrix = reshape(p_fdr, size(p_vals));

stat_basic = struct();
stat_basic.t = t_vals;
stat_basic.p = squeeze(p_vals);
stat_basic.p_fdr = squeeze(p_fdr_matrix);
stat_basic.mask_fdr = squeeze(p_fdr_matrix) < 0.05;
stat_basic.freq = GA_freq_pure.freq;
stat_basic.time = GA_freq_pure.time;
stat_basic.label = common_labels;

save(fullfile(tfr_out,'TFR_statistics_basic.mat'),'stat_basic','-v7.3');
fprintf('✓ Basic statistics saved\n');

%% ============ VISUALIZATIONS: ALL ROIs ============
fprintf('\n========================================\n');
fprintf('STEP 5: GENERATING VISUALIZATIONS\n');
fprintf('========================================\n\n');

roi_names = fieldnames(ROIs);
band_names = fieldnames(freq_bands);

%% --- 5A: MULTI-ROI BAND TIME COURSES ---
fprintf('5A. Creating multi-ROI band time courses...\n');

for b = 1:length(band_names)
    band = band_names{b};
    fr = freq_bands.(band);
    fidx = find(GA_freq_pure.freq >= fr(1) & GA_freq_pure.freq <= fr(2));
    
    fig = figure('Color','w','Position',[50 50 1600 1000],'Visible','off');
    sgtitle(sprintf('%s Band (%d-%d Hz) - All ROIs', upper(band), fr(1), fr(2)), ...
            'FontSize', 16, 'FontWeight', 'bold');
    
    for r = 1:length(roi_names)
        roi = roi_names{r};
        roi_channels = upper(ROIs.(roi));
        present_roi = intersect(upper(GA_freq_pure.label), roi_channels);
        
        if isempty(present_roi)
            subplot(2,2,r);
            text(0.5,0.5,sprintf('No channels for %s ROI', upper(roi)),...
                 'HorizontalAlignment','center','FontSize',12);
            axis off;
            continue;
        end
        
        % Grand average for this ROI
        chan_idx = ismember(upper(GA_freq_pure.label), present_roi);
        pow_pure = squeeze(mean(mean(GA_freq_pure.powspctrm(chan_idx, fidx, :),1),2));
        pow_ctrl = squeeze(mean(mean(GA_freq_ctrl.powspctrm(chan_idx, fidx, :),1),2));
        
        % Subject-level for SEM
        subj_pure = zeros(nsub, length(GA_freq_pure.time));
        subj_ctrl = zeros(nsub, length(GA_freq_pure.time));
        for i = 1:nsub
            idxc = ismember(upper(freq_pure_avg{i}.label), present_roi);
            if sum(idxc) == 0, continue; end
            fidx_s = find(freq_pure_avg{i}.freq >= fr(1) & freq_pure_avg{i}.freq <= fr(2));
            subj_pure(i,:) = squeeze(mean(mean(freq_pure_avg{i}.powspctrm(idxc, fidx_s, :),1),2));
            subj_ctrl(i,:) = squeeze(mean(mean(freq_ctrl_avg{i}.powspctrm(idxc, fidx_s, :),1),2));
        end
        
        t = GA_freq_pure.time;
        subplot(2,2,r); hold on;
        sem_p = std(subj_pure,[],1)/sqrt(nsub);
        sem_c = std(subj_ctrl,[],1)/sqrt(nsub);
        
        % Shaded error bars
        fill([t fliplr(t)], [pow_pure'-sem_p fliplr(pow_pure'+sem_p)], ...
             colors.pure, 'FaceAlpha',0.2,'EdgeColor','none');
        fill([t fliplr(t)], [pow_ctrl'-sem_c fliplr(pow_ctrl'+sem_c)], ...
             colors.ctrl, 'FaceAlpha',0.2,'EdgeColor','none');
        
        % Lines
        plot(t, pow_pure, 'LineWidth',2.5,'Color',colors.pure,'DisplayName','PURE');
        plot(t, pow_ctrl, 'LineWidth',2.5,'Color',colors.ctrl,'DisplayName','CTRL');
        
        % Formatting
        plot([0 0], ylim, 'k--', 'LineWidth',1.5, 'HandleVisibility','off');
        title(sprintf('%s ROI (%d channels)', upper(roi), numel(present_roi)), 'FontSize', 12);
        xlabel('Time (s)'); 
        ylabel('Power change (%)'); 
        grid on;
        xlim([t(1) t(end)]);
        if r == 1, legend('show', 'Location', 'best'); end
        set(gca, 'FontSize', 10);
    end
    
    saveas(fig, fullfile(tfr_out, sprintf('TFR_band_%s_all_ROIs.png', band)));
    close(fig);
    fprintf('  ✓ %s band (all ROIs)\n', upper(band));
end

%% --- 5B: THETA DETAILED COMPARISON ---
fprintf('5B. Creating detailed theta ROI comparison...\n');

band = 'theta';
fr = freq_bands.(band);
fidx = find(GA_freq_pure.freq >= fr(1) & GA_freq_pure.freq <= fr(2));

fig = figure('Color','w','Position',[100 100 1400 800],'Visible','off');

% Plot 1: Time courses overlaid
subplot(2,2,[1 2]); hold on;
line_styles = {'-', '--', '-.', ':'};
for r = 1:length(roi_names)
    roi = roi_names{r};
    roi_channels = upper(ROIs.(roi));
    present_roi = intersect(upper(GA_freq_diff.label), roi_channels);
    if isempty(present_roi), continue; end
    
    chan_idx = ismember(upper(GA_freq_diff.label), present_roi);
    pow_diff = squeeze(mean(mean(GA_freq_diff.powspctrm(chan_idx, fidx, :),1),2));
    
    t = GA_freq_pure.time;
    plot(t, pow_diff, 'LineWidth', 2.5, 'LineStyle', line_styles{r}, ...
         'DisplayName', upper(roi));
end
plot([0 0], ylim, 'k--', 'LineWidth', 1.5, 'HandleVisibility', 'off');
title('Theta Power Difference (PURE - CTRL) - All ROIs', 'FontSize', 14);
xlabel('Time (s)'); ylabel('Power difference (%)');
legend('show', 'Location', 'best');
grid on; xlim([t(1) t(end)]);

% Plot 2: Bar chart of average difference (200-600ms)
time_window = [0.2 0.6];
tidx = find(GA_freq_pure.time >= time_window(1) & GA_freq_pure.time <= time_window(2));

subplot(2,2,3);
bar_data = zeros(length(roi_names), 1);
bar_labels = cell(length(roi_names), 1);

for r = 1:length(roi_names)
    roi = roi_names{r};
    roi_channels = upper(ROIs.(roi));
    present_roi = intersect(upper(GA_freq_pure.label), roi_channels);
    
    if isempty(present_roi)
        bar_data(r) = NaN;
    else
        chan_idx = ismember(upper(GA_freq_pure.label), present_roi);
        pow_p = mean(mean(mean(GA_freq_pure.powspctrm(chan_idx, fidx, tidx),2),3),1);
        pow_c = mean(mean(mean(GA_freq_ctrl.powspctrm(chan_idx, fidx, tidx),2),3),1);
        bar_data(r) = pow_p - pow_c;
    end
    bar_labels{r} = upper(roi);
end

bar(bar_data, 'FaceColor', colors.diff);
set(gca, 'XTickLabel', bar_labels);
ylabel('Power difference (%)');
title('Theta Difference (200-600ms)');
grid on;

% Plot 3: Peak latency comparison
subplot(2,2,4);
peak_latencies = zeros(length(roi_names), 1);

for r = 1:length(roi_names)
    roi = roi_names{r};
    roi_channels = upper(ROIs.(roi));
    present_roi = intersect(upper(GA_freq_diff.label), roi_channels);
    
    if isempty(present_roi)
        peak_latencies(r) = NaN;
    else
        chan_idx = ismember(upper(GA_freq_diff.label), present_roi);
        pow_diff = squeeze(mean(mean(GA_freq_diff.powspctrm(chan_idx, fidx, :),1),2));
        
        % Find peak in 0-800ms window
        post_idx = find(GA_freq_pure.time >= 0 & GA_freq_pure.time <= 0.8);
        [~, max_idx] = max(pow_diff(post_idx));
        peak_latencies(r) = GA_freq_pure.time(post_idx(1) + max_idx - 1) * 1000;
    end
end

bar(peak_latencies, 'FaceColor', [0.3 0.6 0.3]);
set(gca, 'XTickLabel', bar_labels);
ylabel('Peak latency (ms)');
title('Theta Peak Latency (0-800ms)');
grid on;

sgtitle('THETA BAND (4-8 Hz) - ROI COMPARISON', 'FontSize', 16, 'FontWeight', 'bold');
saveas(fig, fullfile(tfr_out, 'TFR_theta_ROI_comparison.png'));
close(fig);
fprintf('  ✓ Theta ROI comparison\n');

%% --- 5C: STATISTICAL MASK (OCCIPITAL) ---
fprintf('5C. Creating statistical mask...\n');

occ = upper(ROIs.occipital);
present_occ = intersect(upper(stat_basic.label), occ);

if ~isempty(present_occ)
    fig = figure('Color','w','Position',[150 150 1200 800],'Visible','off');
    
    % Average across occipital channels
    occ_idx = ismember(upper(stat_basic.label), present_occ);
    t_avg = squeeze(mean(stat_basic.t(occ_idx,:,:),1));
    mask_avg = squeeze(mean(stat_basic.mask_fdr(occ_idx,:,:),1));
    
    subplot(2,1,1);
    imagesc(stat_basic.time, stat_basic.freq, t_avg);
    axis xy; colorbar; colormap(jet);
    caxis([-5 5]);
    title('t-values (PURE vs CTRL) - Occipital ROI');
    xlabel('Time (s)'); ylabel('Frequency (Hz)');
    
    subplot(2,1,2);
    imagesc(stat_basic.time, stat_basic.freq, mask_avg);
    axis xy; colorbar; colormap(gray);
    title('Significant pixels (FDR < 0.05) - Occipital ROI');
    xlabel('Time (s)'); ylabel('Frequency (Hz)');
    
    saveas(fig, fullfile(tfr_out,'TFR_statistics_mask.png'));
    close(fig);
    fprintf('  ✓ Statistical mask\n');
end

%% --- 5D: OVERVIEW TFR (OCCIPITAL) ---
fprintf('5D. Creating overview TFR...\n');

if ~isempty(present_occ)
    fig = figure('Color','w','Position',[50 50 1400 900],'Visible','off');
    
    cfgp = [];
    cfgp.channel = present_occ;
    cfgp.baseline = 'no';
    cfgp.xlim = [-0.5 1.0];
    cfgp.ylim = [2 50];
    cfgp.zlim = [-50 50];
    cfgp.colorbar = 'yes';
    if ~isempty(layout), cfgp.layout = layout; end
    
    subplot(2,1,1);
    ft_singleplotTFR(cfgp, GA_freq_pure);
    title('PURE - Occipital');
    
    subplot(2,1,2);
    ft_singleplotTFR(cfgp, GA_freq_diff);
    title('DIFFERENCE (PURE - CTRL) - Occipital');
    
    saveas(fig, fullfile(tfr_out,'TFR_overview_occipital.png'));
    close(fig);
    fprintf('  ✓ Overview TFR\n');
end

%% ============ ROI SUMMARY TABLE ============
fprintf('\n========================================\n');
fprintf('STEP 6: GENERATING SUMMARY REPORTS\n');
fprintf('========================================\n\n');

fprintf('6A. Creating ROI summary table...\n');

% Create summary table
summary_table = cell(length(roi_names)+1, length(band_names)+1);
summary_table{1,1} = 'ROI';
for b = 1:length(band_names)
    summary_table{1,b+1} = upper(band_names{b});
end

for r = 1:length(roi_names)
    roi = roi_names{r};
    summary_table{r+1,1} = upper(roi);
    
    roi_channels = upper(ROIs.(roi));
    present_roi = intersect(upper(GA_freq_pure.label), roi_channels);
    
    if isempty(present_roi)
        for b = 1:length(band_names)
            summary_table{r+1,b+1} = 'N/A';
        end
        continue;
    end
    
    chan_idx = ismember(upper(GA_freq_pure.label), present_roi);
    
    for b = 1:length(band_names)
        band = band_names{b};
        fr = freq_bands.(band);
        fidx = find(GA_freq_pure.freq >= fr(1) & GA_freq_pure.freq <= fr(2));
        
        pow_p = mean(mean(mean(GA_freq_pure.powspctrm(chan_idx, fidx, tidx),2),3),1);
        pow_c = mean(mean(mean(GA_freq_ctrl.powspctrm(chan_idx, fidx, tidx),2),3),1);
        diff = pow_p - pow_c;
        
        summary_table{r+1,b+1} = sprintf('%+.2f%%', diff);
    end
end

% Save ROI summary table
fid = fopen(fullfile(tfr_out, 'TFR_ROI_summary.txt'), 'w');
fprintf(fid, '====================================\n');
fprintf(fid, 'TFR ANALYSIS - ROI COMPARISON\n');
fprintf(fid, 'Time Window: 200-600ms\n');
fprintf(fid, 'Generated: %s\n', datestr(now));
fprintf(fid, '====================================\n\n');

for i = 1:size(summary_table,1)
    fprintf(fid, '%-12s', summary_table{i,1});
    for j = 2:size(summary_table,2)
        fprintf(fid, ' | %10s', summary_table{i,j});
    end
    fprintf(fid, '\n');
    if i == 1
        fprintf(fid, '%s\n', repmat('-', 1, 70));
    end
end
fclose(fid);
fprintf('  ✓ ROI summary table saved\n');

%% ============ MAIN SUMMARY REPORT ============
fprintf('6B. Creating main summary report...\n');

report_file = fullfile(tfr_out,'TFR_analysis_summary.txt');
fid = fopen(report_file,'w');
fprintf(fid,'====================================\n');
fprintf(fid,'TFR ANALYSIS SUMMARY\n');
fprintf(fid,'Generated: %s\n', datestr(now));
fprintf(fid,'====================================\n\n');

fprintf(fid,'SUBJECTS\n');
fprintf(fid,'--------\n');
fprintf(fid,'Included (n=%d): %s\n', numel(good_subjects), strjoin(good_subjects, ', '));
if ~isempty(failed_subjects)
    fprintf(fid,'Failed (n=%d): %s\n\n', numel(failed_subjects), strjoin(failed_subjects, ', '));
end

fprintf(fid,'\nTRIAL COUNTS\n');
fprintf(fid,'------------\n');
fprintf(fid,'PURE: mean=%.1f, range=[%d-%d]\n', mean(trial_counts.pure), min(trial_counts.pure), max(trial_counts.pure));
fprintf(fid,'CTRL: mean=%.1f, range=[%d-%d]\n\n', mean(trial_counts.ctrl), min(trial_counts.ctrl), max(trial_counts.ctrl));

fprintf(fid,'BAND POWER BY ROI (200-600ms window)\n');
fprintf(fid,'-------------------------------------\n\n');

for r = 1:length(roi_names)
    roi = roi_names{r};
    fprintf(fid,'%s ROI:\n', upper(roi));
    
    roi_channels = upper(ROIs.(roi));
    present_roi = intersect(upper(GA_freq_pure.label), roi_channels);
    
    if isempty(present_roi)
        fprintf(fid,'  No channels available\n\n');
        continue;
    end
    
    chan_idx = ismember(upper(GA_freq_pure.label), present_roi);
    
    for b = 1:length(band_names)
        band = band_names{b};
        fr = freq_bands.(band);
        fidx = find(GA_freq_pure.freq >= fr(1) & GA_freq_pure.freq <= fr(2));
        
        pow_p = mean(mean(mean(GA_freq_pure.powspctrm(chan_idx, fidx, tidx),2),3),1);
        pow_c = mean(mean(mean(GA_freq_ctrl.powspctrm(chan_idx, fidx, tidx),2),3),1);
        
        fprintf(fid,'  %8s (%2d-%2dHz): PURE=%7.2f%%, CTRL=%7.2f%%, DIFF=%+7.2f%%\n', ...
            upper(band), fr(1), fr(2), pow_p, pow_c, pow_p-pow_c);
    end
    fprintf(fid,'\n');
end

fprintf(fid,'STATISTICAL RESULTS\n');
fprintf(fid,'-------------------\n');
n_sig = sum(stat_basic.mask_fdr(:));
n_total = numel(stat_basic.mask_fdr);
fprintf(fid,'Significant pixels (FDR < 0.05): %d / %d (%.2f%%)\n', n_sig, n_total, 100*n_sig/n_total);

fclose(fid);
fprintf('  ✓ Main summary report saved\n');

%% ============ SAVE METADATA ============
save(fullfile(tfr_out,'TFR_pipeline_metadata.mat'),...
    'good_subjects','failed_subjects','trial_counts',...
    'freq_bands','ROIs','-v7.3');

%% ============ COMPLETION ============
fprintf('\n========================================\n');
fprintf('TFR PIPELINE COMPLETE!\n');
fprintf('========================================\n');
fprintf('Results directory: %s\n\n', tfr_out);

fprintf('FILES GENERATED:\n');
fprintf('----------------\n');
fprintf('Data files:\n');
fprintf('  • TFR_data_grand.mat (grand averages)\n');
fprintf('  • TFR_statistics_basic.mat (t-tests & FDR)\n');
fprintf('  • TFR_pipeline_metadata.mat (parameters)\n');
fprintf('  • subjects/[subject]_TFR_avg.mat (x%d)\n\n', nsub);

fprintf('Figures (all ROIs):\n');
fprintf('  • TFR_band_delta_all_ROIs.png\n');
fprintf('  • TFR_band_theta_all_ROIs.png\n');
fprintf('  • TFR_band_alpha_all_ROIs.png\n');
fprintf('  • TFR_band_beta_all_ROIs.png\n');
fprintf('  • TFR_band_gamma_all_ROIs.png\n');
fprintf('  • TFR_theta_ROI_comparison.png\n');
fprintf('  • TFR_overview_occipital.png\n');
fprintf('  • TFR_statistics_mask.png\n\n');

fprintf('Reports:\n');
fprintf('  • TFR_analysis_summary.txt (main report)\n');
fprintf('  • TFR_ROI_summary.txt (ROI comparison table)\n\n');

fprintf('Subjects analyzed: %d/%d\n', nsub, numel(subjects));
if ~isempty(failed_subjects)
    fprintf('Failed subjects: %s\n', strjoin(failed_subjects, ', '));
end
fprintf('Completion time: %s\n', datestr(now));
fprintf('========================================\n');

%% ============ HELPER FUNCTION: FDR CORRECTION ============
function [h, crit_p, adj_ci, adj_p]=fdr_bh(pvals,q,method,report)
% Benjamini & Hochberg (1995) FDR correction
% Simplified version for this pipeline
%
% INPUTS:
%   pvals - vector or matrix of p-values
%   q - FDR level (default: 0.05)
%   method - 'pdep' (default) or 'dep'
%   report - 'yes' or 'no' (default: 'no')
%
% OUTPUTS:
%   h - hypothesis test results (1=reject null, 0=accept)
%   crit_p - critical p-value threshold
%   adj_ci - adjusted confidence intervals [not computed]
%   adj_p - adjusted p-values

if nargin<2, q=0.05; end
if nargin<3, method='pdep'; end
if nargin<4, report='no'; end

s=size(pvals);
if (length(s)>2) || s(1)>1
    pvals=pvals(:);
end

m=length(pvals);
[pvals_sorted, sort_ids]=sort(pvals);

if strcmpi(method,'pdep')
    % Positive dependence or independence
    thresh=(1:m)*q/m;
elseif strcmpi(method,'dep')
    % Arbitrary dependence
    thresh=(1:m)*q/(m*sum(1./(1:m)));
else
    error('Unknown method: %s', method);
end

% Weighted p-values
wtd_p=m*pvals_sorted./(1:m)';

% Find rejections
rej=pvals_sorted<=thresh';

% Find maximum significant index
max_id=find(rej,1,'last');

if isempty(max_id)
    crit_p=0;
    h=pvals*0;
    adj_p=ones(size(pvals));
else
    crit_p=pvals_sorted(max_id);
    h=pvals<=crit_p;
    
    % Adjusted p-values (cumulative minimum of weighted p-values)
    adj_p_sorted = zeros(m,1);
    adj_p_sorted(m) = min(wtd_p(m), 1);
    for i = (m-1):-1:1
        adj_p_sorted(i) = min(wtd_p(i), adj_p_sorted(i+1));
    end
    adj_p = adj_p_sorted;
end

% No adjusted CI computed
adj_ci=[NaN NaN];

% Restore original order
h(sort_ids)=h;
adj_p(sort_ids)=adj_p;

% Reshape to original
adj_p=reshape(adj_p,s);
h=reshape(h,s);

if strcmpi(report,'yes')
    fprintf('FDR Correction Results:\n');
    fprintf('  Critical p-value: %.6f\n', crit_p);
    fprintf('  Rejected hypotheses: %d / %d\n', sum(h(:)), numel(h));
end

end