function EEG6 = step6_bad_channels_artifacts(EEG5, outdir)
    ensure_dir(outdir);
    bad_channels_dir = fullfile(outdir, 'bad_channels');
    ensure_dir(bad_channels_dir);

    % Show the artifacts and bad channels and compare them with the good channels
    % Step: Remove bad channels
    EEG6 = pop_clean_rawdata(EEG5,'FlatlineCriterion',5, ...
        'ChannelCriterion',0.8, 'LineNoiseCriterion',4, ...
        'Highpass',[0.1,1], 'BurstCriterion',20, 'WindowCriterion',0.25, ...
        'BurstRejection','on', 'Distance','Euclidian', ...
        'WindowCriterionTolerances',[-inf 7]);

    % Identify bad channels
    bad_channels = setdiff({EEG5.chanlocs.labels}, {EEG6.chanlocs.labels});
    fprintf('Bad channels removed: %s\n', strjoin(bad_channels, ', '));

    % Plot bad channels
    if ~isempty(bad_channels)
        fig = figure('Visible', 'off');
        for i = 1:numel(bad_channels)
            ch_idx = find(strcmp({EEG5.chanlocs.labels}, bad_channels{i}));
            subplot(numel(bad_channels), 1, i);
            plot(EEG5.data(ch_idx, :));
            title(sprintf('Bad Channel: %s', bad_channels{i}));
            xlabel('Time (samples)'); ylabel('Amplitude (\muV)');
        end
        saveas(fig, fullfile(bad_channels_dir, 'bad_channels.png'));
        close(fig);
    end

    % Select a few good channels and plot them
    good_channels = intersect({EEG5.chanlocs.labels}, {EEG6.chanlocs.labels});
    selected_good_channels = good_channels(1:min(3, numel(good_channels))); % Select up to 3 good channels

    fig = figure('Visible', 'off');
    for i = 1:numel(selected_good_channels)
        ch_idx = find(strcmp({EEG6.chanlocs.labels}, selected_good_channels{i}));
        subplot(numel(selected_good_channels), 1, i);
        plot(EEG6.data(ch_idx, :));
        title(sprintf('Good Channel: %s', selected_good_channels{i}));
        xlabel('Time (samples)'); ylabel('Amplitude (\muV)');
    end
    saveas(fig, fullfile(bad_channels_dir, 'good_channels.png'));
    close(fig);

    % Plot before and after artifact removal for multiple channels
    fig = figure('Visible', 'off');
    num_channels_to_plot = min(5, EEG5.nbchan); % Plot up to 5 channels
    for i = 1:num_channels_to_plot
        subplot(5, 2, 2 * i - 1);
        plot(EEG5.data(i, :));
        title(sprintf('Before Artifact Removal: Channel %s', EEG5.chanlocs(i).labels));
        xlabel('Time (samples)'); ylabel('Amplitude (\muV)');

        subplot(5, 2, 2 * i);
        plot(EEG6.data(i, :));
        title(sprintf('After Artifact Removal: Channel %s', EEG6.chanlocs(i).labels));
        xlabel('Time (samples)'); ylabel('Amplitude (\muV)');
    end
    saveas(fig, fullfile(bad_channels_dir, 'before_after_artifact_removal.png'));
    close(fig);

    % Save EEG plots after artifact removal
    save_eeg_plots(EEG6, outdir, '06_badchan_after');
end
