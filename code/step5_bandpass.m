%% ======================= STEP 5: Bandpass 0.3–50 Hz =====================
function EEG5 = step5_bandpass(EEG4, outdir)
    ensure_dir(outdir);
    save_eeg_plots(EEG4, outdir, '05_bandpass_before');
    EEG5 = pop_eegfiltnew(EEG4,'locutoff',0.3,'hicutoff',50);
    save_eeg_plots(EEG5, outdir, '05_bandpass_after');
end
