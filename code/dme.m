

%% ======================= STEP 3: Downsample ==============================
function EEG3 = step3_downsample(EEG2b, outdir)
    ensure_dir(outdir);
    save_eeg_plots(EEG2b, outdir, '03_downsample_before');
    EEG3 = pop_resample(EEG2b, 250);
    save_eeg_plots(EEG3, outdir, '03_downsample_after');
end

%% ======================= STEP 4: Drop non-EEG (ECG/EOG) =================
function EEG4 = step4_remove_noneeg(EEG3, outdir)
    ensure_dir(outdir);
    save_eeg_plots(EEG3, outdir, '04_rmNoneeg_before');
    [~,~,~,excludeIdx] = find_aux_channels(EEG3);
    if ~isempty(excludeIdx)
        EEG4 = pop_select(EEG3,'nochannel', excludeIdx);
    else
        EEG4 = EEG3;
        warning('No ECG/EOG labels found; skipping removal.');
    end
    save_eeg_plots(EEG4, outdir, '04_rmNoneeg_after');
end

%% ======================= STEP 5: Bandpass 0.3–50 Hz =====================
function EEG5 = step5_bandpass(EEG4, outdir)
    ensure_dir(outdir);
    save_eeg_plots(EEG4, outdir, '05_bandpass_before');
    EEG5 = pop_eegfiltnew(EEG4,'locutoff',0.3,'hicutoff',50);
    save_eeg_plots(EEG5, outdir, '05_bandpass_after');
end

%% ======================= STEP 6: Remove bad channels ====================
function EEG6 = step6_bad_channels(EEG5, outdir)
    ensure_dir(outdir);
    save_eeg_plots(EEG5, outdir, '06_badchan_before');
    EEG6 = pop_clean_rawdata(EEG5,'FlatlineCriterion',5, ...
        'ChannelCriterion',0.8, 'LineNoiseCriterion',4, ...
        'Highpass',[0.75 1.25], 'BurstCriterion','off', ...
        'WindowCriterion','off', 'BurstRejection','off', ...
        'Distance','Euclidian', 'WindowCriterionTolerances','off');
    save_eeg_plots(EEG6, outdir, '06_badchan_after');
end

%% ======================= STEP 7: ASR (bursts) ============================
function EEG7 = step7_asr(EEG6, outdir)
    ensure_dir(outdir);
    save_eeg_plots(EEG6, outdir, '07_asr_before');
    EEG7 = pop_clean_rawdata(EEG6,'FlatlineCriterion','off', ...
        'ChannelCriterion','off', 'LineNoiseCriterion','off', ...
        'Highpass','off', 'BurstCriterion',20, 'WindowCriterion',0.25, ...
        'BurstRejection','on', 'Distance','Euclidian', ...
        'WindowCriterionTolerances',[-inf 7]);
    save_eeg_plots(EEG7, outdir, '07_asr_after');
end

%% ======================= STEP 8: Average reference ======================
function EEG8 = step8_reref(EEG7, outdir)
    ensure_dir(outdir);
    save_eeg_plots(EEG7, outdir, '08_reref_before');
    EEG8 = pop_reref(EEG7, []);
    save_eeg_plots(EEG8, outdir, '08_reref_after');
end

%% ======================= STEP 9: ICA + ICLabel prune ====================
function EEG9 = step9_ica_iclabel(EEG8, outdir)
    ensure_dir(outdir);
    save_eeg_plots(EEG8, outdir, '09_ica_before');

    EEG9 = pop_runica(EEG8,'icatype','runica','concatcond','on','options',{'pca',-1});
    EEG9 = pop_iclabel(EEG9,'default');
    % [Brain, Muscle, Eye, Heart, Line Noise, Channel Noise, Other]
    EEG9 = pop_icflag(EEG9, [NaN NaN; 0.8 1; 0.8 1; NaN NaN; NaN NaN; NaN NaN; NaN NaN]);
    EEG9 = pop_subcomp(EEG9, []);
    save_eeg_plots(EEG9, outdir, '09_ica_after');
end

%% ======================= UTIL: Extract event latencies ===================
function [eventLatency,event_idx] = extract_eventLatency(EEG,eventType)
    X = false(numel(EEG.event),1);
    eventLatency = zeros(numel(EEG.event),1);
    for ii = 1:numel(EEG.event)
        if ischar(EEG.event(ii).type) && strcmpi(EEG.event(ii).type,eventType)
            X(ii) = true;
            eventLatency(ii) = EEG.event(ii).latency;
        end
    end
    eventLatency = eventLatency(X);
    event_idx = find(X);
end
