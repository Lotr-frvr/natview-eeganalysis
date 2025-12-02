%% c3_erp_analysis_group_cleaned.m
% Cleaned & robust Group ERP analysis: PURE_PERSON vs CONTROL_NONSHOT
% - Reduced console chatter
% - Robust topoplot & cluster visualization (checks shapes)
% - Requires EEGLAB + FieldTrip (paths set earlier)

clear; clc; close all;

%% ---------------- TOOLBOX INITIALIZATION ----------------
addpath('/home/hp/Fieldtrip'); ft_defaults;
eeglab nogui;

%% ---------------- USER SETTINGS ----------------
subjects = {'sub-01','sub-02','sub-04','sub-05','sub-06','sub-07','sub-08','sub-10',...
            'sub-12','sub-13','sub-14','sub-15','sub-16','sub-17','sub-18','sub-19',...
            'sub-20','sub-21','sub-22'};

root_epochs = '/home/hp/Desktop/natview-eeganalysis/analysis/epochs/';
group_out = fullfile(root_epochs, 'group_results');
if ~exist(group_out,'dir'), mkdir(group_out); end

% windows / cluster params
windows.full = [0.0 0.8];
n_permutations = 5000;
cluster_alpha = 0.05;
alpha_threshold = 0.025;

% ROIs
ROIs = struct();
ROIs.occipital = {'O1','O2','Oz','POz','PO3','PO4','PO7','PO8'};
ROIs.parietal = {'Pz','P3','P4','P7','P8','CPz','CP3','CP4'};
ROIs.frontal = {'Fz','F3','F4','F7','F8','FC3','FC4','FCz'};
ROIs.prefrontal = {'AF3','AF4','FP1','FP2','AFz'};
ROIs.temporal_right = {'T8','TP8','FT8','P8'};
ROIs.temporal_left = {'T7','TP7','FT7','P7'};

colors = struct('pure',[0.2 0.5 0.8],'ctrl',[0.9 0.4 0.1],'diff',[0.5 0.2 0.6]);

fprintf('GROUP ERP ANALYSIS (cleaned) - started %s\n', datestr(now));

%% ---------------- LOAD / BALANCE SUBJECTS ----------------
tlk_pure = {}; tlk_ctrl = {}; good_subjects = {};
trial_counts = struct('pure',[],'ctrl',[]);

for s = 1:numel(subjects)
    subj = subjects{s};
    subj_dir = fullfile(root_epochs, subj);
    pure_path = fullfile(subj_dir,'ep_PURE_PERSON.set');
    ctrl_path = fullfile(subj_dir,'ep_CONTROL_NONSHOT.set');
    if ~exist(pure_path,'file') || ~exist(ctrl_path,'file'); continue; end

    EEG_p = pop_loadset('filename','ep_PURE_PERSON.set','filepath',subj_dir);
    EEG_c = pop_loadset('filename','ep_CONTROL_NONSHOT.set','filepath',subj_dir);

    % balance CONTROL to PURE if needed
    n_p = EEG_p.trials; n_c = EEG_c.trials;
    if n_p == 0 || n_c == 0
        continue;
    end

    if n_c > n_p
        % convert raw trial structure and subsample trials
        ft_c_trials = eeglab2fieldtrip(EEG_c, 'preprocessing', 'none');
        rng('shuffle');
        sel = randperm(n_c, n_p);
        cfg_sub.trials = sel;
        ft_c_sel = ft_selectdata(cfg_sub, ft_c_trials);
        ft_c = ft_timelockanalysis([], ft_c_sel);
    else
        ft_c = eeglab2fieldtrip(EEG_c, 'timelock');
    end
    ft_p = eeglab2fieldtrip(EEG_p, 'timelock');

    % keep only EEG channels if present
    try
        ft_p = ft_selectdata(struct('channel','EEG'), ft_p);
    catch
        % some versions expect channel list, skip if fails
    end
    try
        ft_c = ft_selectdata(struct('channel','EEG'), ft_c);
    catch
    end

    % uppercase labels
    ft_p.label = cellfun(@(x)upper(x), ft_p.label, 'UniformOutput', false);
    ft_c.label = cellfun(@(x)upper(x), ft_c.label, 'UniformOutput', false);

    tlk_pure{end+1} = ft_p;
    tlk_ctrl{end+1} = ft_c;
    good_subjects{end+1} = subj;
    trial_counts.pure(end+1) = n_p;
    trial_counts.ctrl(end+1) = n_c;
end

nsub = numel(good_subjects);
if nsub < 3
    error('Need >=3 subjects. Found %d', nsub);
end

%% ---------------- GRAND AVERAGES ----------------
GA_pure = ft_timelockgrandaverage([], tlk_pure{:});
GA_ctrl = ft_timelockgrandaverage([], tlk_ctrl{:});
GA_diff = GA_pure;
GA_diff.avg = GA_pure.avg - GA_ctrl.avg;
t = GA_pure.time;

%% ---------------- LAYOUT / NEIGHBOURS ----------------
% try a template layout, fallback handled by FT
layout = [];
try
    layout = ft_prepare_layout(struct('layout','standard_1020.elc'));
catch
    try
        layout = ft_prepare_layout(struct('layout','biosemi64.lay'));
    catch
        % leave layout empty and warn later
    end
end

% build elec struct (if layout present)
if ~isempty(layout) && isfield(layout,'pos')
    elec_struct.label = layout.label;
    elec_struct.chanpos = layout.pos;
    elec_struct.elecpos = layout.pos;
    elec_struct.unit = 'm';
    elec_struct.tra = eye(numel(layout.label));
else
    elec_struct = [];
end

% attach elec to GAs and subjects if available
if ~isempty(elec_struct)
    GA_pure.elec = elec_struct;
    GA_ctrl.elec = elec_struct;
    GA_diff.elec = elec_struct;
    for i = 1:nsub
        tlk_pure{i}.elec = elec_struct;
        tlk_ctrl{i}.elec = elec_struct;
    end
end

% neighbours using distance (if elec present)
if ~isempty(elec_struct)
    cfgN.method = 'distance';
    cfgN.elec = elec_struct;
    cfgN.neighbourdist = 0.15;
    cfgN.feedback = 'no';
    neighbours = ft_prepare_neighbours(cfgN);
else
    neighbours = [];
end

%% ---------------- CLUSTER STATISTICS ----------------
cfgs = [];
cfgs.channel = 'all';
cfgs.latency = windows.full;
cfgs.method = 'montecarlo';
cfgs.statistic = 'depsamplesT';
cfgs.correctm = 'cluster';
cfgs.clusteralpha = cluster_alpha;
cfgs.clusterstatistic = 'maxsum';
cfgs.minnbchan = 2;
cfgs.tail = 0;
cfgs.clustertail = 0;
cfgs.alpha = alpha_threshold;
cfgs.numrandomization = n_permutations;
cfgs.parameter = 'avg';
cfgs.computeprob = 'yes';
if ~isempty(neighbours), cfgs.neighbours = neighbours; end

% design matrix (paired)
design = zeros(2, 2*nsub);
design(1,1:nsub) = 1; design(1,nsub+1:2*nsub) = 2;
design(2,1:nsub) = 1:nsub; design(2,nsub+1:2*nsub) = 1:nsub;
cfgs.design = design; cfgs.uvar = 2; cfgs.ivar = 1;

% run cluster test (peak-level message only)
fprintf('Running cluster permutation test (%d permutations)...\n', cfgs.numrandomization);
stat = ft_timelockstatistics(cfgs, tlk_pure{:}, tlk_ctrl{:});
fprintf('Cluster test finished.\n');

%% ---------------- EXTRACT SIGNIFICANT CLUSTERS ----------------
sig_pos = []; sig_neg = [];
if isfield(stat,'posclusters') && ~isempty(stat.posclusters)
    posp = [stat.posclusters.prob];
    sig_pos = find(posp < 0.05);
end
if isfield(stat,'negclusters') && ~isempty(stat.negclusters)
    negp = [stat.negclusters.prob];
    sig_neg = find(negp < 0.05);
end

% compact summary
fprintf('Subjects: %d. Mean trials PURE=%.1f CTRL=%.1f\n', nsub, mean(trial_counts.pure), mean(trial_counts.ctrl));
fprintf('Significant POS clusters: %d. Significant NEG clusters: %d\n', numel(sig_pos), numel(sig_neg));

save(fullfile(group_out,'group_stat.mat'),'stat','GA_pure','GA_ctrl','GA_diff',...
     'good_subjects','ROIs','windows','neighbours','trial_counts');

%% ---------------- ROI ERPs & difference waves (saved quiet) ----------------
roi_names = fieldnames(ROIs);
n_roi = numel(roi_names);

fig1 = figure('Color','w','Visible','off','Position',[50 50 1600 1000]);
for r = 1:n_roi
    roi_name = roi_names{r};
    roi_chans = upper(ROIs.(roi_name));
    data_pure = nan(nsub, numel(t)); data_ctrl = nan(nsub, numel(t));
    for i = 1:nsub
        lbl = tlk_pure{i}.label;
        idx = ismember(lbl, roi_chans);
        if any(idx)
            data_pure(i,:) = mean(tlk_pure{i}.avg(idx,:),1);
            data_ctrl(i,:) = mean(tlk_ctrl{i}.avg(idx,:),1);
        end
    end
    m_p = nanmean(data_pure,1); sem_p = nanstd(data_pure,0,1)./sqrt(sum(~isnan(data_pure(:,1))));
    m_c = nanmean(data_ctrl,1); sem_c = nanstd(data_ctrl,0,1)./sqrt(sum(~isnan(data_ctrl(:,1))));
    subplot(2,3,r); hold on;
    fill([t fliplr(t)], [m_p-sem_p fliplr(m_p+sem_p)], colors.pure, 'FaceAlpha',0.2,'EdgeColor','none');
    fill([t fliplr(t)], [m_c-sem_c fliplr(m_c+sem_c)], colors.ctrl, 'FaceAlpha',0.2,'EdgeColor','none');
    plot(t,m_p,'Color',colors.pure,'LineWidth',2.5); plot(t,m_c,'Color',colors.ctrl,'LineWidth',2.5);
    line([0 0], ylim,'Color','k','LineStyle','--'); xlabel('Time (s)'); ylabel('\muV');
    title(strrep(upper(roi_name),'_',' '),'FontWeight','bold'); grid on; xlim([t(1) t(end)]);
end
sgtitle('ROI-Averaged ERPs: PURE vs CONTROL');
saveas(fig1,fullfile(group_out,'ROI_ERPs.png'));
savefig(fig1,fullfile(group_out,'ROI_ERPs.fig'));
close(fig1);

% Difference waves
fig2 = figure('Color','w','Visible','off','Position',[100 100 1600 1000]);
for r = 1:n_roi
    roi_name = roi_names{r};
    roi_chans = upper(ROIs.(roi_name));
    data_diff = nan(nsub,numel(t));
    for i = 1:nsub
        lbl = tlk_pure{i}.label;
        idx = ismember(lbl, roi_chans);
        if any(idx)
            data_diff(i,:) = mean(tlk_pure{i}.avg(idx,:) - tlk_ctrl{i}.avg(idx,:),1);
        end
    end
    m_diff = nanmean(data_diff,1); sem_diff = nanstd(data_diff,0,1)./sqrt(sum(~isnan(data_diff(:,1))));
    subplot(2,3,r); hold on;
    fill([t fliplr(t)], [m_diff-sem_diff fliplr(m_diff+sem_diff)], colors.diff, 'FaceAlpha',0.3,'EdgeColor','none');
    plot(t, m_diff, 'Color', colors.diff, 'LineWidth',2.5);
    line([0 0], ylim,'Color','k','LineStyle','--'); xlabel('Time (s)'); ylabel('\muV');
    title(strrep(upper(roi_name),'_',' '),'FontWeight','bold'); grid on; xlim([t(1) t(end)]);
end
sgtitle('Difference Waves (PURE - CONTROL)');
saveas(fig2,fullfile(group_out,'Difference_Waves.png'));
savefig(fig2,fullfile(group_out,'Difference_Waves.fig'));
close(fig2);

%% ---------------- CLUSTER VISUALIZATION (robust & quiet) ----------------
if ~isempty(sig_pos) || ~isempty(sig_neg)
    fig3 = figure('Color','w','Visible','off','Position',[150 150 1400 800]);
    % time indices used in stat (if any)
    stat_time = [];
    if isfield(stat,'time'), stat_time = stat.time; end
    % attempt to use stat.stat as chan x time, else try to reconstruct
    if isfield(stat,'stat') && ~isempty(stat.stat)
        sstat = stat.stat;
        % If stat is channel x 1, try to expand to channel x time using ref/ cirange or mask
        if isvector(sstat) && size(sstat,2)==1 && isfield(stat,'posclusterslabelmat')
            % build a time-averaged t-value per channel from the mask
            % find any significant cluster (pos or neg) and build mask
            mask = false(size(stat.posclusterslabelmat));
            if ~isempty(stat.posclusterslabelmat)
                mask = mask | (stat.posclusterslabelmat > 0);
            end
            if isfield(stat,'negclusterslabelmat') && ~isempty(stat.negclusterslabelmat)
                mask = mask | (stat.negclusterslabelmat > 0);
            end
            if any(mask(:))
                % compute average of ref across the mask if available, else use stat.ref
                if isfield(stat,'ref') && ~isempty(stat.ref)
                    tmap = mean(stat.ref .* mask, 2);
                else
                    tmap = sstat; % fallback
                end
                chanvals = tmap;
            else
                chanvals = sstat;
            end
        elseif ismatrix(sstat) && size(sstat,2) > 1
            % chan x time; we will trim to the analysis window
            if isempty(stat_time)
                chanvals = mean(sstat,2);
            else
                % find indices matching cfgs.latency
                tidx = find(stat_time >= cfgs.latency(1) & stat_time <= cfgs.latency(2));
                if ~isempty(tidx)
                    chanvals = mean(sstat(:,tidx),2);
                else
                    chanvals = mean(sstat,2);
                end
            end
        else
            chanvals = sstat; % fallback
        end
    else
        chanvals = [];
    end

    % Plot t-value matrix if stat has mask/time
    % Use pos/neg label matrices if present
    if isfield(stat,'posclusterslabelmat') || isfield(stat,'negclusterslabelmat')
        % try to use posclusterslabelmat or neg...
        lblmat = [];
        if isfield(stat,'posclusterslabelmat') && ~isempty(stat.posclusterslabelmat)
            lblmat = stat.posclusterslabelmat;
        elseif isfield(stat,'negclusterslabelmat') && ~isempty(stat.negclusterslabelmat)
            lblmat = stat.negclusterslabelmat;
        end
        if ~isempty(lblmat) && isfield(stat,'time')
            imagesc(stat.time, 1:size(lblmat,1), double(lblmat));
            axis xy; colormap('parula'); colorbar; xlabel('Time (s)'); ylabel('Channel');
            title('Cluster label matrix (example)');
            set(gca,'YTick',1:length(stat.label),'YTickLabel',stat.label,'FontSize',6);
        end
    end

    % Topography: compute channel vector for strongest pos OR neg cluster
    subplot(2,2,3); hold on;
    plottedTopo = false;
    if ~isempty(sig_pos)
        c = sig_pos(1);
        % compute mask for cluster c
        if isfield(stat,'posclusterslabelmat')
            mask = (stat.posclusterslabelmat == c);
            % convert mask to channel vector
            if ~isempty(mask)
                chan_mean = mean(mask,2); % channels that participated (fractional)
                % use stat.ref or stat.stat to get t-values if present
                if isfield(stat,'stat') && size(stat.stat,2) > 1
                    % average stat over timepoints where mask>0
                    tmask = any(mask,1);
                    if any(tmask)
                        topo_vals = mean(stat.stat(:,tmask),2);
                    else
                        topo_vals = mean(stat.stat,2);
                    end
                elseif ~isempty(chanvals)
                    topo_vals = chanvals;
                else
                    topo_vals = chan_mean;
                end
                % prepare timelock-like struct for ft_topoplotER
                tmp = [];
                tmp.avg = topo_vals;
                tmp.label = stat.label;
                tmp.time = mean(cfgs.latency);
                tmp.dimord = 'chan_time';
                if ~isempty(layout)
                    cfgt = []; cfgt.layout = layout; cfgt.parameter = 'avg'; cfgt.comment = 'no';
                    try
                        ft_topoplotER(cfgt,tmp);
                        title(sprintf('POS cluster %d (p=%.4f)', c, stat.posclusters(c).prob));
                        plottedTopo = true;
                    catch
                        % skip on failure
                    end
                end
            end
        end
    end

    if ~plottedTopo && ~isempty(sig_neg)
        c = sig_neg(1);
        if isfield(stat,'negclusterslabelmat')
            mask = (stat.negclusterslabelmat == c);
            if ~isempty(mask)
                if isfield(stat,'stat') && size(stat.stat,2) > 1
                    tmask = any(mask,1);
                    if any(tmask)
                        topo_vals = mean(stat.stat(:,tmask),2);
                    else
                        topo_vals = mean(stat.stat,2);
                    end
                elseif ~isempty(chanvals)
                    topo_vals = chanvals;
                else
                    topo_vals = mean(mask,2);
                end
                tmp = []; tmp.avg = topo_vals; tmp.label = stat.label; tmp.time = mean(cfgs.latency); tmp.dimord='chan_time';
                if ~isempty(layout)
                    cfgt = []; cfgt.layout = layout; cfgt.parameter='avg'; cfgt.comment='no';
                    try
                        ft_topoplotER(cfgt,tmp);
                        title(sprintf('NEG cluster %d (p=%.4f)', c, stat.negclusters(c).prob));
                        plottedTopo = true;
                    catch
                    end
                end
            end
        end
    end

    % Cluster time course (subplot)
    subplot(2,2,4); hold on;
    if isfield(stat,'stat') && ismatrix(stat.stat)
        if isfield(stat,'time')
            plot(stat.time, mean(stat.stat,1),'LineWidth',1.5);
            xlabel('Time (s)'); ylabel('Mean stat'); title('Mean stat timecourse');
        end
    end

    saveas(fig3, fullfile(group_out,'Cluster_Results_cleaned.png'));
    savefig(fig3, fullfile(group_out,'Cluster_Results_cleaned.fig'));
    close(fig3);
end

%% ---------------- TOPOGRAPHIC SEQUENCE (safe averaging) ----------------
if ~isempty(layout)
    centers = [0.05,0.10,0.15,0.20,0.30,0.40,0.50,0.60,0.70,0.80];
    halfwin = 0.025;
    fig4 = figure('Color','w','Visible','off','Position',[200 200 1600 600]);
    for k = 1:numel(centers)
        subplot(2,5,k);
        tmin = centers(k)-halfwin; tmax = centers(k)+halfwin;
        tind = find(GA_diff.time >= tmin & GA_diff.time <= tmax);
        if isempty(tind)
            axis off; title(sprintf('%d ms - no data',round(centers(k)*1000)));
            continue;
        end
        tmp = GA_diff;
        tmp.avg = mean(GA_diff.avg(:,tind),2);
        tmp.time = mean(GA_diff.time(tind));
        tmp.dimord = 'chan_time';
        cfgt = []; cfgt.layout = layout; cfgt.parameter = 'avg'; cfgt.comment='no'; cfgt.marker='off';
        try
            ft_topoplotER(cfgt, tmp);
            title(sprintf('%d ms', round(centers(k)*1000)));
        catch
            axis off; title(sprintf('%d ms - failed', round(centers(k)*1000)));
        end
    end
    sgtitle('Difference Topography Over Time (PURE - CONTROL)');
    saveas(fig4, fullfile(group_out,'Topography_Sequence_cleaned.png'));
    savefig(fig4, fullfile(group_out,'Topography_Sequence_cleaned.fig'));
    close(fig4);
end

%% ---------------- REPORT (minimal) ----------------
report_file = fullfile(group_out,'ANALYSIS_SUMMARY.txt');
fid = fopen(report_file,'w');
fprintf(fid,'Group ERP analysis summary - %s\n\n', datestr(now));
fprintf(fid,'Subjects included: %d\n', nsub);
fprintf(fid,'Trials per subject (PURE mean, CTRL mean): %.1f, %.1f\n', mean(trial_counts.pure), mean(trial_counts.ctrl));
fprintf(fid,'Significant POS clusters: %d\n', numel(sig_pos));
fprintf(fid,'Significant NEG clusters: %d\n', numel(sig_neg));
fclose(fid);

fprintf('Analysis complete. Results saved in %s\n', group_out);
