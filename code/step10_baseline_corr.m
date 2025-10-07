function epochList_bc = step10_baseline_corr(epochList, EEGinfo, outdir, mode)
    ensure_dir(outdir);
    Fs = EEGinfo.srate;
    epochList_bc = epochList;

    % Define baseline window: pre-stimulus period within each epoch
    pre_stim_sec = 0.2; % 200 ms
    pre_samples = round(pre_stim_sec * Fs);

    for i = 1:numel(epochList)
        ep = epochList{i};
        if isempty(ep), continue; end

        % Compute baseline from first pre-stimulus samples
        n_samples = size(ep,2);
        baseline_idx = 1:min(pre_samples, n_samples);
        baseline = mean(ep(:, baseline_idx), 2); % mean across time for each channel

        % Apply baseline correction
        epochList_bc{i} = ep - baseline;
    end

    % ----------------- Visualize one example -----------------
    exIdx = find(~cellfun(@isempty, epochList_bc),1);
    if ~isempty(exIdx)
        % choose first good channel
        ch = find(~all(isnan(EEGinfo.data),2),1,'first');

        t = (0:size(epochList_bc{exIdx},2)-1)/Fs;
        fig = figure('Visible','off');
        subplot(2,1,1);
        plot(t, epochList{exIdx}(ch,:)); title('Before baseline'); grid on;
        subplot(2,1,2);
        plot(t, epochList_bc{exIdx}(ch,:)); title(sprintf('After baseline (%s)',mode)); grid on;
        xlabel('Time (s)'); ylabel('\muV');

        % save plots in the same outdir
        print(fig, fullfile(outdir, sprintf('09_baseline_example_%s.png',mode)),'-dpng','-r150');
        close(fig);
    end
end
