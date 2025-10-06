
%% ======================= STEP 2b: Pulse artifact (BCG) removal ===========
function EEG2b = step2b_pulse_artifact(EEG2a, outdir)
    ensure_dir(outdir);
    save_eeg_plots(EEG2a, outdir, '02b_pulse_before');
    assert(exist('pop_fmrib_pas','file')==2, 'FMRIB plugin missing.');
    EEG2b = pop_fmrib_pas(EEG2a, 'QRS', 'median'); % template subtraction
    save_eeg_plots(EEG2b, outdir, '02b_pulse_after');
end
