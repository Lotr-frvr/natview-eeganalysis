%% ============================================================
%           ERP ANALYSIS & for erp analysis is it bette
% ============================================================
clear; clc; close all;
eeglab;

epochDir = './epochs/sub-01';

characters = {'BOY','DOG','MOM'};
conditions = {'PURE','11','00'};      % PURE vs BOY_11 vs BOY_00

group_channels.occ = {'O1','O2','Oz','POz'};
group_channels.par = {'Pz','P3','P4','PO3','PO4'};
group_channels.fro = {'Fz','F3','F4','FCz'};

%% Helper to load epochs
load_epochs = @(file) pop_loadset('filename', file, 'filepath', epochDir);

%% Helper to compute averaged ERP and SEM
compute_avg = @(EEG) deal( ...
    squeeze(mean(EEG.data,3)), ...           % avg ERP [channels x time]
    squeeze(std(EEG.data,[],3)/sqrt(size(EEG.data,3))) ); % SEM

%% Helper to plot ERP with SEM
plot_erp = @(t,erp,sem,cols,titleName) ...
    shaded_erp_plot(t,erp,sem,cols,titleName);


%% Color palette
cols = {[0 0.3 0.8], [0.8 0.2 0.2], [0.1 0.6 0.1]}; % PURE / 11 / 00

%% ======================================================================
%            LOOP OVER CHARACTERS (BOY, DOG, MOM)
% ======================================================================
for c = 1:length(characters)

    charName = characters{c};
    fprintf('\n====== ERP ANALYSIS: %s ======\n', charName);

    %% --- Load datasets ---
    EEG_pure = load_epochs(['ep_PURE_' charName '.set']);
    if exist([epochDir 'ep_' charName '_11.set'],'file')
        EEG_11   = load_epochs(['ep_' charName '_11.set']);
    else
        EEG_11 = []; disp(['No 11 control for ' charName]);
    end
    if exist([epochDir 'ep_' charName '_00.set'],'file')
        EEG_00   = load_epochs(['ep_' charName '_00.set']);
    else
        EEG_00 = []; disp(['No 00 control for ' charName]);
    end

    %% Time vector
    t = EEG_pure.times/1000;   % convert ms → s

    %% --- Compute averages ---
    [erp_p, sem_p] = compute_avg(EEG_pure);
    if ~isempty(EEG_11), [erp_11, sem_11] = compute_avg(EEG_11); end
    if ~isempty(EEG_00), [erp_00, sem_00] = compute_avg(EEG_00); end

    %% ==================================================================
    %             CHANNEL-GROUP PLOTS
    % ==================================================================
    groups = fieldnames(group_channels);

    for g = 1:length(groups)
        grp = groups{g};
        chans = group_channels.(grp);

        % find channel indices that exist
        idx = find(ismember({EEG_pure.chanlocs.labels}, chans));

        if isempty(idx), continue; end

        % average across channels in group
        pure_grp = mean(erp_p(idx,:),1);
        sem_p_grp = mean(sem_p(idx,:),1);

        if ~isempty(EEG_11)
            ctrl11_grp = mean(erp_11(idx,:),1);
            sem_11_grp = mean(sem_11(idx,:),1);
        else
            ctrl11_grp = []; sem_11_grp = [];
        end

        if ~isempty(EEG_00)
            ctrl00_grp = mean(erp_00(idx,:),1);
            sem_00_grp = mean(sem_00(idx,:),1);
        else
            ctrl00_grp = []; sem_00_grp = [];
        end

        % Build matrices for plotting
        ERP_mat = [];
        SEM_mat = [];

        ERP_mat(1,:) = pure_grp; SEM_mat(1,:) = sem_p_grp;
        if ~isempty(ctrl11_grp)
            ERP_mat(2,:) = ctrl11_grp; SEM_mat(2,:) = sem_11_grp;
        end
        if ~isempty(ctrl00_grp)
            ERP_mat(3,:) = ctrl00_grp; SEM_mat(3,:) = sem_00_grp;
        end

        plot_erp(t, ERP_mat, SEM_mat, cols, ...
            sprintf('%s - %s Channels ERP', charName, upper(grp)));
    end

    %% ============================================================
    %           DIFFERENCE WAVE PLOTS (PURE - CONTROL)
    % ============================================================
    if ~isempty(EEG_11)
        diff11 = pure_grp - ctrl11_grp;
        figure; plot(t, diff11,'LineWidth',2,'Color',[0 0 0.6]);
        title([charName ' Difference (PURE - 11 control)']);
        xlabel('Time (s)'); ylabel('µV'); grid on; axis tight;
    end

    if ~isempty(EEG_00)
        diff00 = pure_grp - ctrl00_grp;
        figure; plot(t, diff00,'LineWidth',2,'Color',[0.6 0 0]);
        title([charName ' Difference (PURE - 00 control)']);
        xlabel('Time (s)'); ylabel('µV'); grid on; axis tight;
    end

    %% ============================================================
    %           TOPOGRAPHIC MAPS AT KEY LATENCIES
    % ============================================================
    key_latencies = [0.1 0.2 0.3];   % 100ms, 200ms, 300ms

    for k = 1:length(key_latencies)
        [~,ix] = min(abs(t - key_latencies(k)));
        figure('Color',[1 1 1]);
        topoplot(erp_p(:,ix), EEG_pure.chanlocs);
        title(sprintf('%s - PURE @ %.0f ms',charName,key_latencies(k)*1000), 'FontWeight','bold');
        colorbar;
    end

end

fprintf('\n===== ERP ANALYSIS COMPLETE =====\n');

%% Helper: shaded plot function
function shaded_erp_plot(t,erp,sem,cols,titleName)
    figure('Color',[1 1 1],'Position',[200 150 900 400]);
    hold on;

    for i=1:size(erp,1)
        c = cols{i};
        fill([t fliplr(t)], ...
             [erp(i,:)-sem(i,:) fliplr(erp(i,:)+sem(i,:))], ...
             c,'FaceAlpha',0.18,'EdgeColor','none');
        plot(t, erp(i,:), 'Color', c, 'LineWidth', 2);
    end

    xlabel('Time (s)'); ylabel('µV');
    title(titleName,'FontSize',16,'FontWeight','bold');
    legend({'PURE','11','00'},'FontSize',12);
    grid on; axis tight;
end
