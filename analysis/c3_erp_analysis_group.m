%% c3_erp_analysis_group_IMPROVED.m
% Group ERP analysis: PURE_PERSON vs CONTROL_NONSHOT
% Enhanced with proper visualizations and cluster-based permutation testing
% Requires EEGLAB + FieldTrip

clear; clc; close all;

%% ============================================================================
%%                          TOOLBOX INITIALIZATION
%% ============================================================================
addpath('/home/hp/Fieldtrip');
ft_defaults;

eeglab nogui;

%% ============================================================================
%%                             USER SETTINGS
%% ============================================================================
subjects = {'sub-01','sub-02','sub-04','sub-05','sub-06','sub-07','sub-08','sub-10',...
            'sub-12','sub-13','sub-14','sub-15','sub-16','sub-17','sub-18','sub-19',...
            'sub-20','sub-21','sub-22'};

root_epochs = '/home/hp/Desktop/natview-eeganalysis/analysis/epochs/';
group_out = fullfile(root_epochs, 'group_results');
if ~exist(group_out,'dir'), mkdir(group_out); end

% Analysis windows for different cognitive processes
windows = struct();
windows.early_sensory = [0.05 0.20];      % 50-200 ms: Early visual processing
windows.cognitive = [0.20 0.50];           % 200-500 ms: Cognitive integration
windows.narrative = [0.30 0.80];           % 300-800 ms: Narrative processing
windows.full = [0.0 0.8];                 % Full window for exploratory

% Cluster parameters
n_permutations = 5000;                     % More permutations for stability
cluster_alpha = 0.05;
alpha_threshold = 0.025;                   % Two-tailed

% Define ROIs with proper anatomical grouping
ROIs = struct();
ROIs.occipital = {'O1','O2','Oz','POz','PO3','PO4','PO7','PO8'};
ROIs.parietal = {'Pz','P3','P4','P7','P8','CPz','CP3','CP4'};
ROIs.frontal = {'Fz','F3','F4','F7','F8','FC3','FC4','FCz'};
ROIs.prefrontal = {'AF3','AF4','FP1','FP2','AFz'};
ROIs.temporal_right = {'T8','TP8','FT8','P8'};
ROIs.temporal_left = {'T7','TP7','FT7','P7'};

% Color scheme for plots
colors = struct('pure',[0.2 0.5 0.8],'ctrl',[0.9 0.4 0.1],'diff',[0.5 0.2 0.6]);

fprintf('\n===============================================================\n');
fprintf('   GROUP ERP ANALYSIS: PURE_PERSON vs CONTROL_NONSHOT\n');
fprintf('   Started: %s\n', datestr(now));
fprintf('===============================================================\n');

%% ============================================================================
%%                            LOAD SUBJECT DATA
%% ============================================================================
tlk_pure = {}; 
tlk_ctrl = {}; 
good_subjects = {};
trial_counts = struct('pure',[],'ctrl',[]);

fprintf('\nLoading subject data...\n');
fprintf('%-10s | %-12s | %-12s | Status\n', 'Subject', 'PURE trials', 'CTRL trials');
fprintf('-----------------------------------------------------------\n');

for s = 1:numel(subjects)
    subj = subjects{s};
    subj_dir = fullfile(root_epochs, subj);
    pure_path = fullfile(subj_dir,'ep_PURE_PERSON.set');
    ctrl_path = fullfile(subj_dir,'ep_CONTROL_NONSHOT.set');
    
    if ~exist(pure_path,'file') || ~exist(ctrl_path,'file')
        fprintf('%-10s | %-12s | %-12s | MISSING\n', subj, '-', '-');
        continue;
    end
    
    % Load EEGLAB datasets
    EEG_p = pop_loadset('filename','ep_PURE_PERSON.set','filepath',subj_dir);
    EEG_c = pop_loadset('filename','ep_CONTROL_NONSHOT.set','filepath',subj_dir);
    
    % Convert to FieldTrip timelock format
    ft_p = eeglab2fieldtrip(EEG_p,'timelock');
    ft_c = eeglab2fieldtrip(EEG_c,'timelock');
    
    % Select only EEG channels (removes any non-EEG if present)
    ft_p = ft_selectdata(struct('channel','EEG'), ft_p);
    ft_c = ft_selectdata(struct('channel','EEG'), ft_c);
    
    % Ensure consistent uppercase channel labels
    ft_p.label = upper(ft_p.label);
    ft_c.label = upper(ft_c.label);
    
    % Store data
    tlk_pure{end+1} = ft_p;
    tlk_ctrl{end+1} = ft_c;
    good_subjects{end+1} = subj;
    trial_counts.pure(end+1) = EEG_p.trials;
    trial_counts.ctrl(end+1) = EEG_c.trials;
    
    fprintf('%-10s | %12d | %12d | OK\n', subj, EEG_p.trials, EEG_c.trials);
end

nsub = numel(good_subjects);
fprintf('-----------------------------------------------------------\n');
fprintf('Total included: %d subjects\n', nsub);
fprintf('Mean trials - PURE: %.1f (±%.1f), CTRL: %.1f (±%.1f)\n', ...
    mean(trial_counts.pure), std(trial_counts.pure), ...
    mean(trial_counts.ctrl), std(trial_counts.ctrl));

if nsub < 3
    error('Insufficient subjects (n=%d). Need at least 3 for group statistics.', nsub);
end

%% ============================================================================
%%                         COMPUTE GRAND AVERAGES
%% ============================================================================
fprintf('\nComputing grand averages...\n');
cfg = [];
cfg.keepindividual = 'no';
GA_pure = ft_timelockgrandaverage(cfg, tlk_pure{:});
GA_ctrl = ft_timelockgrandaverage(cfg, tlk_ctrl{:});

% Compute difference wave
GA_diff = GA_pure;
GA_diff.avg = GA_pure.avg - GA_ctrl.avg;

t = GA_pure.time;
fprintf('Time vector: %.3f to %.3f s (%d samples)\n', t(1), t(end), length(t));

%% ============================================================================
%%                   PREPARE LAYOUT & ELECTRODE STRUCTURE
%% ============================================================================
fprintf('\nPreparing electrode layout...\n');
cfgL = []; 
cfgL.layout = 'standard_1020.elc';
layout = ft_prepare_layout(cfgL);

% Create electrode structure from layout
elec_struct = struct();
elec_struct.label = layout.label;
elec_struct.chanpos = layout.pos;
elec_struct.elecpos = layout.pos;
elec_struct.unit = 'm';
elec_struct.tra = eye(numel(layout.label));

% Attach to grand averages
GA_pure.elec = elec_struct;
GA_ctrl.elec = elec_struct;
GA_diff.elec = elec_struct;

% Attach to individual subjects
for i = 1:nsub
    tlk_pure{i}.elec = elec_struct;
    tlk_ctrl{i}.elec = elec_struct;
end

fprintf('Layout: %d channels\n', length(layout.label));

%% ============================================================================
%%                        COMPUTE NEIGHBOUR STRUCTURE
%% ============================================================================
fprintf('\nComputing spatial neighbours...\n');
cfgN = [];
cfgN.method = 'distance';
cfgN.elec = elec_struct;
cfgN.neighbourdist = 0.15;  % 15 cm (reasonable for standard 10-20)
cfgN.feedback = 'no';

neighbours = ft_prepare_neighbours(cfgN);
n_neighb = arrayfun(@(x)length(x.neighblabel), neighbours);
fprintf('Neighbours: mean=%.1f, median=%.0f, range=[%d-%d]\n', ...
    mean(n_neighb), median(n_neighb), min(n_neighb), max(n_neighb));

%% ============================================================================
%%                    CLUSTER-BASED PERMUTATION TEST
%% ============================================================================
fprintf('\n===============================================================\n');
fprintf('   CLUSTER-BASED PERMUTATION TEST\n');
fprintf('===============================================================\n');

% We'll test the full window 
% SINCE THERE WAS NO RESULT IN THE NARRATIVE 
test_window = windows.full;
fprintf('Analysis window: [%.0f - %.0f] ms\n', test_window(1)*1000, test_window(2)*1000);

cfgs = [];
cfgs.channel = 'all';
cfgs.latency = test_window;
cfgs.method = 'montecarlo';
cfgs.statistic = 'depsamplesT';
cfgs.correctm = 'cluster';
cfgs.clusteralpha = cluster_alpha;
cfgs.clusterstatistic = 'maxsum';
cfgs.clusterthreshold = 'nonparametric_individual';
cfgs.minnbchan = 2;
cfgs.tail = 0;                    % Two-tailed test
cfgs.clustertail = 0;
cfgs.alpha = alpha_threshold;
cfgs.numrandomization = n_permutations;
cfgs.neighbours = neighbours;
cfgs.parameter = 'avg';
cfgs.computeprob = 'yes';

% Design matrix for paired comparison
design = zeros(2, 2*nsub);
design(1, 1:nsub) = 1;                    % Condition 1 = PURE
design(1, nsub+1:end) = 2;                % Condition 2 = CTRL
design(2, :) = repmat(1:nsub, 1, 2);      % Subject pairing

cfgs.design = design;
cfgs.uvar = 2;  % Unit variable (subject)
cfgs.ivar = 1;  % Independent variable (condition)

fprintf('Running %d permutations (this may take several minutes)...\n', n_permutations);
tic;
stat = ft_timelockstatistics(cfgs, tlk_pure{:}, tlk_ctrl{:});
elapsed = toc;
fprintf('Permutation test completed in %.1f seconds (%.2f min)\n', elapsed, elapsed/60);

%% ============================================================================
%%                         EXTRACT CLUSTER RESULTS
%% ============================================================================
fprintf('\n--- CLUSTER RESULTS ---\n');

sig_pos = [];
sig_neg = [];

if isfield(stat,'posclusters') && ~isempty(stat.posclusters)
    sig_pos = find([stat.posclusters.prob] < 0.05);
end

if isfield(stat,'negclusters') && ~isempty(stat.negclusters)
    sig_neg = find([stat.negclusters.prob] < 0.05);
end

% Print positive clusters
if ~isempty(stat.posclusters)
    fprintf('\nPOSITIVE clusters found: %d\n', length(stat.posclusters));
    fprintf('  %-8s | %-12s | %-10s\n', 'Cluster', 'p-value', 'Significant');
    fprintf('  --------------------------------------------\n');
    for c = 1:min(10, length(stat.posclusters))
        is_sig = ismember(c, sig_pos);
        sig_str = 'No';
        if is_sig, sig_str = '*** YES'; end
        fprintf('  %8d | %12.4f | %10s\n', c, stat.posclusters(c).prob, sig_str);
    end
end

% Print negative clusters
if ~isempty(stat.negclusters)
    fprintf('\nNEGATIVE clusters found: %d\n', length(stat.negclusters));
    fprintf('  %-8s | %-12s | %-10s\n', 'Cluster', 'p-value', 'Significant');
    fprintf('  --------------------------------------------\n');
    for c = 1:min(10, length(stat.negclusters))
        is_sig = ismember(c, sig_neg);
        sig_str = 'No';
        if is_sig, sig_str = '*** YES'; end
        fprintf('  %8d | %12.4f | %10s\n', c, stat.negclusters(c).prob, sig_str);
    end
end

if isempty(sig_pos) && isempty(sig_neg)
    fprintf('\n>>> No significant clusters detected (p < 0.05)\n');
else
    fprintf('\n>>> %d significant cluster(s) detected!\n', length(sig_pos)+length(sig_neg));
end

%% Save results
save(fullfile(group_out,'group_stat.mat'),'stat','GA_pure','GA_ctrl','GA_diff',...
     'good_subjects','ROIs','windows','neighbours','trial_counts');

%% ============================================================================
%%                          VISUALIZATION: ROI ERPS
%% ============================================================================
fprintf('\nGenerating ROI ERP plots...\n');

roi_names = fieldnames(ROIs);
n_roi = length(roi_names);

fig1 = figure('Color','w','Position',[50 50 1600 1000]);

for r = 1:n_roi
    roi_name = roi_names{r};
    roi_chans = upper(ROIs.(roi_name));
    
    % Extract ROI data for each subject
    data_pure = zeros(nsub, length(t));
    data_ctrl = zeros(nsub, length(t));
    
    for i = 1:nsub
        labels = tlk_pure{i}.label;
        idx = ismember(labels, roi_chans);
        
        if sum(idx) > 0
            data_pure(i,:) = mean(tlk_pure{i}.avg(idx,:), 1);
            data_ctrl(i,:) = mean(tlk_ctrl{i}.avg(idx,:), 1);
        end
    end
    
    % Compute means and SEM
    m_pure = mean(data_pure, 1);
    sem_pure = std(data_pure, [], 1) / sqrt(nsub);
    
    m_ctrl = mean(data_ctrl, 1);
    sem_ctrl = std(data_ctrl, [], 1) / sqrt(nsub);
    
    m_diff = m_pure - m_ctrl;
    sem_diff = std(data_pure - data_ctrl, [], 1) / sqrt(nsub);
    
    % Plot
    subplot(2, 3, r); hold on;
    
    % Shaded error regions
    fill([t, fliplr(t)], [m_pure-sem_pure, fliplr(m_pure+sem_pure)], ...
         colors.pure, 'FaceAlpha',0.2, 'EdgeColor','none');
    fill([t, fliplr(t)], [m_ctrl-sem_ctrl, fliplr(m_ctrl+sem_ctrl)], ...
         colors.ctrl, 'FaceAlpha',0.2, 'EdgeColor','none');
    
    % Mean lines
    plot(t, m_pure, 'Color', colors.pure, 'LineWidth', 2.5, 'DisplayName','PURE');
    plot(t, m_ctrl, 'Color', colors.ctrl, 'LineWidth', 2.5, 'DisplayName','CTRL');
    
    % Reference lines
    line([0 0], ylim, 'Color','k', 'LineStyle','--', 'LineWidth',1);
    line(xlim, [0 0], 'Color','k', 'LineStyle','-', 'LineWidth',0.5);
    
    % Formatting
    title(strrep(upper(roi_name),'_',' '), 'FontSize',12, 'FontWeight','bold');
    xlabel('Time (s)', 'FontSize',10);
    ylabel('Amplitude (µV)', 'FontSize',10);
    legend('Location','best', 'FontSize',8);
    grid on;
    xlim([t(1) t(end)]);
    set(gca, 'FontSize',9);
end

sgtitle('ROI-Averaged ERPs: PURE vs CONTROL', 'FontSize',14, 'FontWeight','bold');
saveas(fig1, fullfile(group_out,'ROI_ERPs.png'));
savefig(fig1, fullfile(group_out,'ROI_ERPs.fig'));

%% ============================================================================
%%                      VISUALIZATION: DIFFERENCE WAVES
%% ============================================================================
fprintf('Generating difference wave plots...\n');

fig2 = figure('Color','w','Position',[100 100 1600 1000]);

for r = 1:n_roi
    roi_name = roi_names{r};
    roi_chans = upper(ROIs.(roi_name));
    
    % Extract difference data
    data_diff = zeros(nsub, length(t));
    
    for i = 1:nsub
        labels = tlk_pure{i}.label;
        idx = ismember(labels, roi_chans);
        
        if sum(idx) > 0
            data_diff(i,:) = mean(tlk_pure{i}.avg(idx,:) - tlk_ctrl{i}.avg(idx,:), 1);
        end
    end
    
    m_diff = mean(data_diff, 1);
    sem_diff = std(data_diff, [], 1) / sqrt(nsub);
    
    subplot(2, 3, r); hold on;
    
    % Shaded SEM
    fill([t, fliplr(t)], [m_diff-sem_diff, fliplr(m_diff+sem_diff)], ...
         colors.diff, 'FaceAlpha',0.3, 'EdgeColor','none');
    
    % Mean difference
    plot(t, m_diff, 'Color', colors.diff, 'LineWidth',2.5);
    
    % Reference lines
    line([0 0], ylim, 'Color','k', 'LineStyle','--', 'LineWidth',1);
    line(xlim, [0 0], 'Color','k', 'LineStyle','-', 'LineWidth',1);
    
    title(strrep(upper(roi_name),'_',' '), 'FontSize',12, 'FontWeight','bold');
    xlabel('Time (s)', 'FontSize',10);
    ylabel('Difference (µV)', 'FontSize',10);
    grid on;
    xlim([t(1) t(end)]);
    set(gca, 'FontSize',9);
end

sgtitle('Difference Waves (PURE - CONTROL)', 'FontSize',14, 'FontWeight','bold');
saveas(fig2, fullfile(group_out,'Difference_Waves.png'));
savefig(fig2, fullfile(group_out,'Difference_Waves.fig'));

%% ============================================================================
%%                    VISUALIZATION: CLUSTER RESULTS
%% ============================================================================
if ~isempty(sig_pos) || ~isempty(sig_neg)
    fprintf('Generating cluster visualization...\n');
    
    fig3 = figure('Color','w','Position',[150 150 1400 800]);
    
    % Plot 1: Cluster mask over time
    subplot(2,2,[1 2]); hold on;
    
    % Get time indices within analysis window
    t_idx = find(t >= test_window(1) & t <= test_window(2));
    t_clust = t(t_idx);
    
    % Create mask showing significant clusters
    mask_pos = zeros(length(stat.label), length(t_clust));
    mask_neg = zeros(length(stat.label), length(t_clust));
    
    if ~isempty(sig_pos)
        for c = sig_pos
            mask_pos = mask_pos + double(stat.posclusterslabelmat == c);
        end
    end
    
    if ~isempty(sig_neg)
        for c = sig_neg
            mask_neg = mask_neg + double(stat.negclusterslabelmat == c);
        end
    end
    
    % Plot t-values
    imagesc(t_clust, 1:length(stat.label), stat.stat);
    colormap(jet);
    cb = colorbar;
    ylabel(cb, 't-value', 'FontSize',10);
    
    % Overlay significant clusters
    hold on;
    [ch_pos, t_pos] = find(mask_pos > 0);
    [ch_neg, t_neg] = find(mask_neg > 0);
    
    if ~isempty(ch_pos)
        scatter(t_clust(t_pos), ch_pos, 20, 'k', 'filled', 'MarkerFaceAlpha',0.5);
    end
    if ~isempty(ch_neg)
        scatter(t_clust(t_neg), ch_neg, 20, 'w', 'filled', 'MarkerFaceAlpha',0.5);
    end
    
    xlabel('Time (s)', 'FontSize',11);
    ylabel('Channel', 'FontSize',11);
    title('t-values with Significant Clusters Overlaid', 'FontSize',12, 'FontWeight','bold');
    set(gca, 'YTick', 1:length(stat.label), 'YTickLabel', stat.label, 'FontSize',6);
    
    % Plot 2: Topography of strongest cluster
    subplot(2,2,3);
    
    if ~isempty(sig_pos)
        [~, max_idx] = max([stat.posclusters(sig_pos).prob]);
        strongest_clust = sig_pos(max_idx);
        mask = double(stat.posclusterslabelmat == strongest_clust);
        
        cfg_topo = [];
        cfg_topo.layout = layout;
        cfg_topo.parameter = 'stat';
        cfg_topo.comment = 'no';
        cfg_topo.marker = 'on';
        cfg_topo.style = 'straight';
        cfg_topo.colorbar = 'yes';
        
        temp_stat = stat;
        temp_stat.stat = mean(stat.stat .* mask, 2);
        
        ft_topoplotER(cfg_topo, temp_stat);
        title(sprintf('Strongest POS Cluster (p=%.3f)', stat.posclusters(strongest_clust).prob), ...
              'FontSize',10, 'FontWeight','bold');
    end
    
    % Plot 3: Time course of cluster
    subplot(2,2,4); hold on;
    
    if ~isempty(sig_pos) || ~isempty(sig_neg)
        % Average over cluster channels
        if ~isempty(sig_pos)
            [~, max_idx] = max([stat.posclusters(sig_pos).prob]);
            strongest_clust = sig_pos(max_idx);
            mask = sum(double(stat.posclusterslabelmat == strongest_clust), 1) > 0;
            
            plot(t_clust, sum(stat.stat .* (stat.posclusterslabelmat == strongest_clust), 1), ...
                 'Color',colors.pure, 'LineWidth',2, 'DisplayName','POS cluster');
        end
        
        if ~isempty(sig_neg)
            [~, max_idx] = max([stat.negclusters(sig_neg).prob]);
            strongest_clust = sig_neg(max_idx);
            
            plot(t_clust, sum(stat.stat .* (stat.negclusterslabelmat == strongest_clust), 1), ...
                 'Color',colors.ctrl, 'LineWidth',2, 'DisplayName','NEG cluster');
        end
        
        line([0 0], ylim, 'Color','k', 'LineStyle','--');
        line(xlim, [0 0], 'Color','k', 'LineStyle','-');
        xlabel('Time (s)', 'FontSize',10);
        ylabel('Sum of t-values', 'FontSize',10);
        title('Cluster Time Course', 'FontSize',10, 'FontWeight','bold');
        legend('Location','best');
        grid on;
    end
    
    saveas(fig3, fullfile(group_out,'Cluster_Results.png'));
    savefig(fig3, fullfile(group_out,'Cluster_Results.fig'));
end

%% ============================================================================
%%                    VISUALIZATION: TOPOGRAPHIC SEQUENCE
%% ============================================================================
fprintf('Generating topographic sequence...\n');

time_points = [0.05, 0.1, 0.15, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8];
n_times = length(time_points);

fig4 = figure('Color','w','Position',[200 200 1600 600]);

for tp = 1:n_times
    subplot(2, 5, tp);
    
    cfg_topo = [];
    cfg_topo.xlim = [time_points(tp)-0.025 time_points(tp)+0.025];
    cfg_topo.layout = layout;
    cfg_topo.parameter = 'avg';
    cfg_topo.comment = 'no';
    cfg_topo.marker = 'off';
    cfg_topo.style = 'straight';
    cfg_topo.colorbar = 'no';
    cfg_topo.zlim = [-3 3];
    
    ft_topoplotER(cfg_topo, GA_diff);
    title(sprintf('%d ms', round(time_points(tp)*1000)), 'FontSize',10);
end

sgtitle('Difference Topography Over Time (PURE - CONTROL)', 'FontSize',13, 'FontWeight','bold');

% Add colorbar
h = axes('Position',[0.92 0.3 0.02 0.4], 'Visible','off');
colormap(h, jet);
cb = colorbar(h, 'Position',[0.92 0.3 0.02 0.4]);
ylabel(cb, 'Amplitude (µV)', 'FontSize',11);
caxis([-3 3]);

saveas(fig4, fullfile(group_out,'Topography_Sequence.png'));
savefig(fig4, fullfile(group_out,'Topography_Sequence.fig'));

%% ============================================================================
%%                           GENERATE SUMMARY REPORT
%% ============================================================================
report_file = fullfile(group_out, 'ANALYSIS_REPORT.txt');
fid = fopen(report_file, 'w');

fprintf(fid, '===============================================================\n');
fprintf(fid, '     GROUP ERP ANALYSIS REPORT\n');
fprintf(fid, '     PURE_PERSON vs CONTROL_NONSHOT\n');
fprintf(fid, '===============================================================\n\n');

fprintf(fid, 'Analysis Date: %s\n\n', datestr(now));

fprintf(fid, 'SUBJECTS\n');
fprintf(fid, '--------\n');
fprintf(fid, 'Total included: %d\n', nsub);
fprintf(fid, 'Subject IDs: %s\n\n', strjoin(good_subjects, ', '));

fprintf(fid, 'TRIAL COUNTS\n');
fprintf(fid, '------------\n');
fprintf(fid, 'PURE: Mean=%.1f, SD=%.1f, Range=[%d-%d]\n', ...
    mean(trial_counts.pure), std(trial_counts.pure), ...
    min(trial_counts.pure), max(trial_counts.pure));
fprintf(fid, 'CTRL: Mean=%.1f, SD=%.1f, Range=[%d-%d]\n\n', ...
    mean(trial_counts.ctrl), std(trial_counts.ctrl), ...
    min(trial_counts.ctrl), max(trial_counts.ctrl));

fprintf(fid, 'CLUSTER ANALYSIS\n');
fprintf(fid, '----------------\n');
fprintf(fid, 'Time window: [%.0f - %.0f] ms\n', test_window(1)*1000, test_window(2)*1000);
fprintf(fid, 'Permutations: %d\n', n_permutations);
fprintf(fid, 'Cluster alpha: %.3f\n', cluster_alpha);
fprintf(fid, 'Significance threshold: %.3f (two-tailed)\n\n', alpha_threshold);

fprintf(fid, 'RESULTS\n');
fprintf(fid, '-------\n');

if ~isempty(sig_pos)
    fprintf(fid, 'Significant POSITIVE clusters: %d\n', length(sig_pos));
    for i = 1:length(sig_pos)
        c = sig_pos(i);
        fprintf(fid, '  Cluster %d: p = %.4f\n', c, stat.posclusters(c).prob);
    end
else
    fprintf(fid, 'No significant positive clusters\n');
end

if ~isempty(sig_neg)
    fprintf(fid, '\nSignificant NEGATIVE clusters: %d\n', length(sig_neg));
    for i = 1:length(sig_neg)
        c = sig_neg(i);
        fprintf(fid, '  Cluster %d: p = %.4f\n', c, stat.negclusters(c).prob);
    end
else
    fprintf(fid, '\nNo significant negative clusters\n');
end

fprintf(fid, '\n===============================================================\n');
fprintf(fid, 'OUTPUT FILES\n');
fprintf(fid, '===============================================================\n');
fprintf(fid, 'group_stat.mat - Statistical results and grand averages\n');
fprintf(fid, 'ROI_ERPs.png - ROI-averaged ERP plots\n');
fprintf(fid, 'Difference_Waves.png - Difference wave plots\n');
fprintf(fid, 'Topography_Sequence.png - Topographic maps over time\n');
if ~isempty(sig_pos) || ~isempty(sig_neg)
    fprintf(fid, 'Cluster_Results.png - Significant cluster visualization\n');
end
fprintf(fid, 'ANALYSIS_REPORT.txt - This report\n');

fclose(fid);

%% ============================================================================
%%                              COMPLETION
%% ============================================================================
fprintf('\n===============================================================\n');
fprintf('   ANALYSIS COMPLETE!\n');
fprintf('===============================================================\n');
fprintf('Results saved to: %s\n', group_out);
fprintf('Total time: %.2f minutes\n', toc/60);
fprintf('===============================================================\n\n');

close all;