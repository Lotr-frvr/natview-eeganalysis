%% ======================= STEP 3: Downsample ==============================
function EEG3 = step3_downsample(EEG2b, outdir)
    ensure_dir(outdir);
    save_eeg_plots(EEG2b, outdir, '03_downsample_before');
    EEG3 = pop_resample(EEG2b, 250);
    save_eeg_plots(EEG3, outdir, '03_downsample_after');
end