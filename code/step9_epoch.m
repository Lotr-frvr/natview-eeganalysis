function epochList = step9_epoch(EEG, outdir, timestamps, window)
% STEP9_EPOCH: Epoch EEG data based on timestamps and save plots
%
% Usage:
%   epochList = step9_epoch(EEG, outdir, timestamps, window)
%
% Inputs:
%   EEG         - EEGLAB dataset (after cleaning)
%   outdir      - folder to save plots (e.g., figDir/epochs)
%   timestamps  - vector of event timestamps in seconds (optional)
%   window      - [start_sec end_sec] relative to each timestamp (optional)
%
% Output:
%   epochList   - cell array of epochs [channels x samples]

    %% ---------------- Prepare output directory ----------------
    ensure_dir(outdir);

    if nargin < 4 || isempty(window)
        window = [-1 1]; % default: 1s before and after
    end

    %% ---------------- Build timestamps if not provided ----------------
    if nargin < 3 || isempty(timestamps)
        % Hard-coded CSV timestamps
        csv_timestamps = [7.291; 10.833; 21.041; 25.249; 36.749; 39.916; ...
                          43.208; 50.958; 86.208; 91.374; 96.958; 113.874; ...
                          116.166; 131.791; 146.208];
        urevent_timestamps = [];
        if isfield(EEG, 'event') && ~isempty(EEG.event)
            types = {EEG.event.type};
            latencies = [EEG.event.latency];
            s1_mask = strcmpi(types, 'S1');
            urevent_timestamps = latencies(s1_mask) / EEG.srate;
        end
        timestamps = unique([csv_timestamps(:); urevent_timestamps(:)]);
        timestamps = timestamps(~isnan(timestamps));
    end

    %% ---------------- Initialize epoch list ----------------
    Fs = EEG.srate;
    nEvents = numel(timestamps);
    epochList = cell(nEvents,1);

    win_samples = round(window * Fs);
    start_offset = win_samples(1);
    end_offset   = win_samples(2);

    fprintf('Creating %d epochs (%.1f s each)\n', nEvents, diff(window));

    %% ---------------- Loop over timestamps ----------------
    for iEvt = 1:nEvents
        t_sec = timestamps(iEvt);
        center_sample = round(t_sec * Fs);
        idx = (center_sample + start_offset):(center_sample + end_offset);

        % Skip out-of-range epochs
        if idx(1) < 1 || idx(end) > size(EEG.data,2)
            warning('Skipping timestamp %.3f s (out of range)', t_sec);
            continue;
        end

        epochList{iEvt} = EEG.data(:, idx);

        %% ---------- Plot each epoch ----------
        try
            fig = figure('Visible','off');
            tvec = (0:numel(idx)-1)/Fs + window(1); % relative time vector

            % Plot up to 5 channels
            nCh = min(5, size(EEG.data,1));
            plot(tvec, EEG.data(1:nCh, idx)'); 
            xlabel('Time (s)');
            ylabel('Amplitude (\muV)');
            title(sprintf('Epoch %d around %.2f s', iEvt, t_sec));
            grid on;

            % Save timeseries plot
            saveas(fig, fullfile(outdir, sprintf('epoch_%02d_%.2fs_timeseries.png', iEvt, t_sec)));

            % Save PSD-style summary using same figure
            print(fig, fullfile(outdir, sprintf('epoch_%02d_%.2fs_psd.png', iEvt, t_sec)),'-dpng','-r150');

            close(fig);
        catch ME
            warning('Plotting epoch %.2f s failed: %s', t_sec, ME.message);
        end
    end

    %% ---------------- Save summary after all epochs ----------------
    save_eeg_plots(EEG, outdir, '09_Epoch_after');
    fprintf('Epoching complete. Plots saved in: %s\n', outdir);

end

%% ---------------- Helper ----------------
function ensure_dir(d)
    if ~exist(d,'dir')
        mkdir(d);
    end
end
