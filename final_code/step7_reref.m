%% ======================= STEP 7: Average reference ======================
function EEG7 = step7_reref(EEG6, outdir)
    ensure_dir(outdir);
    EEG7 = pop_reref(EEG6, []);
    % save_eeg_plots(EEG7, outdir, '07_reref_after');
end
