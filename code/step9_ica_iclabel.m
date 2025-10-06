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
