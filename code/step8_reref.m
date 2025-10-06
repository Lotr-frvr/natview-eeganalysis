%% ======================= STEP 8: Average reference ======================
function EEG8 = step8_reref(EEG7, outdir)
    ensure_dir(outdir);
    save_eeg_plots(EEG7, outdir, '08_reref_before');
    EEG8 = pop_reref(EEG7, []);
    save_eeg_plots(EEG8, outdir, '08_reref_after');
end
