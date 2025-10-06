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
