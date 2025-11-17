function EEG8 = step9_ica_iclabel(EEG7, outdir)
    ensure_dir(outdir);

    EEG8 = pop_runica(EEG7,'icatype','runica','concatcond','on','options',{'pca',-1});
    EEG8 = pop_iclabel(EEG8,'default');
    % [Brain, Muscle, Eye, Heart, Line Noise, Channel Noise, Other]
    EEG8 = pop_icflag(EEG8, [NaN NaN; 0.8 1; 0.8 1; NaN NaN; NaN NaN; NaN NaN; NaN NaN]);
    EEG8 = pop_subcomp(EEG8, []);
    % save_eeg_plots(EEG8, outdir, '08_ica_after');
end