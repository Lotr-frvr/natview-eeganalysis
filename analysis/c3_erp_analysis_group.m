%% c3_erp_analysis_group.m
% Group ERP analysis: PURE_PERSON vs CONTROL_NONSHOT with cluster permutation
% Uses ep_PURE_PERSON.set and ep_CONTROL_NONSHOT.set created by c2 script.
% Requires EEGLAB and FieldTrip on MATLAB path.

clear; clc; close all;
eeglab; ft_defaults;

%% ---------------- USER SETTINGS ----------------
subjects = {'sub-01','sub-02','sub-03','sub-04','sub-05','sub-06','sub-07','sub-08','sub-10','sub-12','sub-13','sub-14','sub-15','sub-16','sub-17','sub-18','sub-19','sub-20','sub-21','sub-22'};   % subjects 01-22 excluding 09 and 11
root_epochs = '/home/hp/Desktop/natview-eeganalysis/analysis/epochs/';
group_out = fullfile(root_epochs, 'group_results');
if ~exist(group_out,'dir'), mkdir(group_out); end

% Cluster params
cluster_latency = [-0.2 0.8]; % seconds (confirmed)
n_permutations = 2000;
cluster_p_threshold = 0.05;
alpha = 0.025;

% ROIs (BrainProducts 64/EasyCap)
ROIs.occ = {'O1','O2','Oz','POz','PO3','PO4'};
ROIs.par = {'Pz','P3','P4','P7','P8','CPz'};
ROIs.prefrontal = {'AF3','AF4','Fz','F1','F2','FP1','FP2'};
ROIs.rtemporal = {'T8','TP8','P8','FT8','TP7','T7'};

tlk_pure = {}; tlk_ctrl = {}; good_subjects = {};
first_chanlocs = []; % used for topo plotting

for s = 1:numel(subjects)
    subj = subjects{s};
    subj_dir = fullfile(root_epochs, subj);
    fprintf('\n--- Loading subject %s ---\n', subj);

    % expect ep_PURE_PERSON.set and ep_CONTROL_NONSHOT.set inside subj_dir
    pure_file = fullfile(subj_dir,'ep_PURE_PERSON.set');
    ctrl_file = fullfile(subj_dir,'ep_CONTROL_NONSHOT.set');

    if ~exist(pure_file,'file') || ~exist(ctrl_file,'file')
        warning('Missing epoch files for %s (PURE or CONTROL). Skipping.', subj);
        continue;
    end

    EEG_p = pop_loadset('filename', pure_file, 'filepath', subj_dir);
    EEG_c = pop_loadset('filename', ctrl_file, 'filepath', subj_dir);

    if isempty(first_chanlocs)
        first_chanlocs = EEG_p.chanlocs; % store for topographies
    end

    % Convert to FieldTrip timelock, subject-average (keeptrials = 'no')
    cfg = []; cfg.keeptrials = 'no';
    ft_p = eeglab2fieldtrip(EEG_p, 'timelock', 'none');
    ft_c = eeglab2fieldtrip(EEG_c, 'timelock', 'none');

    try
        tlk_p = ft_timelockanalysis(cfg, ft_p);
        tlk_c = ft_timelockanalysis(cfg, ft_c);
    catch ME
        warning('ft_timelockanalysis failed for %s: %s', subj, ME.message);
        continue;
    end

    tlk_pure{end+1} = tlk_p;
    tlk_ctrl{end+1} = tlk_c;
    good_subjects{end+1} = subj;

    fprintf('Loaded %s: PURE trials=%d, CTRL trials=%d\n', subj, EEG_p.trials, EEG_c.trials);
end

nsub = numel(good_subjects);
if nsub < 2
    error('Need at least 2 subjects with both conditions. Found %d.', nsub);
end
fprintf('\nSubjects included in group stats: %s\n', strjoin(good_subjects,', '));

% Grand averages
cfg = [];
GA_pure = ft_timelockgrandaverage(cfg, tlk_pure{:});
GA_ctrl = ft_timelockgrandaverage(cfg, tlk_ctrl{:});
t = GA_pure.time;

% Save grand averages
save(fullfile(group_out,'GA_pure_ctrl.mat'),'GA_pure','GA_ctrl','good_subjects','ROIs');

%% ---------------- Cluster permutation test (paired across subjects) ----------------
cfgs = [];
cfgs.channel = 'all';
cfgs.latency = cluster_latency;
cfgs.method = 'montecarlo';
cfgs.statistic = 'depsamplesT';
cfgs.correctm = 'cluster';
cfgs.clusteralpha = cluster_p_threshold;
cfgs.clusterstatistic = 'maxsum';
cfgs.minnbchan = 2;
cfgs.tail = 0;
cfgs.clustertail = 0;
cfgs.alpha = alpha;
cfgs.numrandomization = n_permutations;

% neighbours (distance-based)
cfg_neigh = [];
cfg_neigh.method = 'distance';
cfg_neigh.channel = GA_pure.label;
cfgs.neighbours = ft_prepare_neighbours(cfg_neigh, GA_pure);

% design matrix for within-subjects paired test
design = zeros(2, 2*nsub);
design(1,1:nsub) = 1; design(1,nsub+1:2*nsub) = 2;
design(2,1:nsub) = 1:nsub; design(2,nsub+1:2*nsub) = 1:nsub;
cfgs.design = design;
cfgs.uvar = 2; cfgs.ivar = 1;

% Run statistics
fprintf('Running cluster permutation (this may take some time)...\n');
stat = ft_timelockstatistics(cfgs, tlk_pure{:}, tlk_ctrl{:});
save(fullfile(group_out,'group_stat_erp_pure_vs_control.mat'),'stat','GA_pure','GA_ctrl','good_subjects','ROIs');

%% ---------------- ROI Grand-average plots (beautiful) ----------------
figure('Color',[1 1 1],'Position',[100 100 1200 900]);
roi_names = fieldnames(ROIs);
nroi = numel(roi_names);
for r = 1:nroi
    roi = ROIs.(roi_names{r});
    % build subject x time arrays
    subj_p = zeros(nsub, numel(t));
    subj_c = zeros(nsub, numel(t));
    for i = 1:nsub
        labels = tlk_pure{i}.label;
        idx = ismember(labels, roi);
        if ~any(idx)
            subj_p(i,:) = nan(1,numel(t)); subj_c(i,:) = nan(1,numel(t));
            continue;
        end
        subj_p(i,:) = mean(tlk_pure{i}.avg(idx,:),1);
        subj_c(i,:) = mean(tlk_ctrl{i}.avg(idx,:),1);
    end
    gm_p = nanmean(subj_p,1); sem_p = nanstd(subj_p,0,1)/sqrt(sum(~isnan(subj_p(:,1))));
    gm_c = nanmean(subj_c,1); sem_c = nanstd(subj_c,0,1)/sqrt(sum(~isnan(subj_c(:,1))));

    subplot(2,2,r); hold on;
    fill([t fliplr(t)], [gm_p-sem_p fliplr(gm_p+sem_p)], [0.85 0.92 1], 'EdgeColor','none');
    plot(t, gm_p, 'b', 'LineWidth', 2);
    fill([t fliplr(t)], [gm_c-sem_c fliplr(gm_c+sem_c)], [1 0.88 0.88], 'EdgeColor','none');
    plot(t, gm_c, 'r', 'LineWidth', 2);
    xlabel('Time (s)'); ylabel('\muV'); title(sprintf('ROI: %s (n=%d)', upper(roi_names{r}), nsub));
    legend({'PURE SEM','PURE','CTRL SEM','CTRL'}); grid on; xlim([t(1) t(end)]);
    line([0 0], ylim,'Color',[0 0 0],'LineStyle','--');
end
savefig(fullfile(group_out,'GA_ROI_ERP.fig'));

%% ---------------- Cluster summary & visualization ----------------
% Identify significant clusters
sig_pos = []; sig_neg = [];
if isfield(stat,'posclusters') && ~isempty(stat.posclusters)
    pos_ps = [stat.posclusters(:).prob];
    sig_pos = find(pos_ps < 0.05);
end
if isfield(stat,'negclusters') && ~isempty(stat.negclusters)
    neg_ps = [stat.negclusters(:).prob];
    sig_neg = find(neg_ps < 0.05);
end
fprintf('Significant positive clusters: %s\n', mat2str(sig_pos));
fprintf('Significant negative clusters: %s\n', mat2str(sig_neg));

% Choose first significant cluster for visualization (if any)
chosen = [];
if ~isempty(sig_pos)
    chosen.type = 'pos'; chosen.idx = sig_pos(1); chosen.p = stat.posclusters(sig_pos(1)).prob;
elseif ~isempty(sig_neg)
    chosen.type = 'neg'; chosen.idx = sig_neg(1); chosen.p = stat.negclusters(sig_neg(1)).prob;
end

if isempty(chosen)
    warning('No significant clusters at p<0.05. Still saving GA plots and data.');
else
    % Extract mask and time window for cluster
    if strcmp(chosen.type,'pos')
        maskmat = stat.posclusterslabelmat == chosen.idx;
    else
        maskmat = stat.negclusterslabelmat == chosen.idx;
    end
    times_idx = any(maskmat,1);
    tmin = t(find(times_idx,1,'first'));
    tmax = t(find(times_idx,1,'last'));
    fprintf('Chosen cluster: %s #%d p=%.4f time=%.3f-%.3f s\n', chosen.type, chosen.idx, chosen.p, tmin, tmax);

    % Topography: average stat across cluster timepoints
    statvec = mean(stat.stat(:,times_idx),2);

    % Use first subject chanlocs for topoplot (EEGLAB topoplot)
    if ~isempty(first_chanlocs)
        try
            figure('Color',[1 1 1]);
            % convert statvec to microvolts-like scale for plotting (not necessary)
            cfgTopo = [];
            cfgTopo.layout = 'easycapM1.lay';
            % Use FieldTrip topoplotER with GA_pure averaged across cluster window
            tmp = GA_pure;
            tmp.avg = mean(GA_pure.avg(:,times_idx),2);
            tmp.time = mean(GA_pure.time(times_idx));
            cfgt = [];
            cfgt.xlim = [tmin tmax];
            cfgt.zlim = 'maxabs';
            cfgt.comment = sprintf('Cluster %d p=%.3f (%.0f-%.0f ms)', chosen.idx, chosen.p, tmin*1000, tmax*1000);
            ft_topoplotER(cfgt, tmp);
            title('Cluster topography (GA)'); colorbar;
            savefig(fullfile(group_out,sprintf('cluster_%d_topo.fig',chosen.idx)));
        catch ME
            warning('Topoplot failed: %s', ME.message);
        end
    end

    % Extract ROI mean across cluster timepoints for each subject and run paired t-test
    roi_plot = ROIs.par; % use parietal ROI as default summary
    subj_vals_p = zeros(nsub,1); subj_vals_c = zeros(nsub,1);
    for i = 1:nsub
        lbls = tlk_pure{i}.label;
        idx_chan = ismember(lbls, roi_plot);
        if ~any(idx_chan)
            subj_vals_p(i) = NaN; subj_vals_c(i) = NaN;
        else
            subj_vals_p(i) = mean(mean(tlk_pure{i}.avg(idx_chan, times_idx),1),2);
            subj_vals_c(i) = mean(mean(tlk_ctrl{i}.avg(idx_chan, times_idx),1),2);
        end
    end
    valid = ~isnan(subj_vals_p) & ~isnan(subj_vals_c);
    subj_vals_p = subj_vals_p(valid); subj_vals_c = subj_vals_c(valid);
    n_valid = numel(subj_vals_p);

    if n_valid >= 2
        [h,pval,ci,stats_t] = ttest(subj_vals_p, subj_vals_c);
        diff = subj_vals_p - subj_vals_c;
        cohens_d = mean(diff)/std(diff);
        fprintf('ROI paired t-test (n=%d) t=%.3f p=%.4f d=%.3f\n', n_valid, stats_t.tstat, pval, cohens_d);

        figure('Color',[1 1 1]);
        hold on;
        scatter(ones(n_valid,1)*0.9, subj_vals_p, 60, 'b','filled','MarkerFaceAlpha',0.6);
        scatter(ones(n_valid,1)*1.1, subj_vals_c, 60, 'r','filled','MarkerFaceAlpha',0.6);
        errorbar(0.9, mean(subj_vals_p), std(subj_vals_p)/sqrt(n_valid), 'k','LineWidth',2);
        errorbar(1  , mean(subj_vals_c), std(subj_vals_c)/sqrt(n_valid), 'k','LineWidth',2);
        xlim([0.6 1.4]); xticks([0.9 1]); xticklabels({'PURE','CTRL'});
        title(sprintf('Cluster window mean (p=%.4f, d=%.2f)', pval, cohens_d));
        savefig(fullfile(group_out,'cluster_ROI_scatter.fig'));
    else
        warning('Not enough valid subjects for ROI t-test (n=%d)', n_valid);
    end
end

fprintf('\nGroup ERP analysis finished. Results saved to:\n%s\n', group_out);
