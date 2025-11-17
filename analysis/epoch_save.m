
%% ============================================================
%   FUNCTION TO EPOCH, BASELINE, CLEAN, SAVE
% ============================================================

function epoch_save(EEG, evt, fname, epoch_win, baseline, reject_amp, outdir)
    if ~any(strcmp({EEG.event.type}, evt))
        fprintf('No events for %s → skipping.\n', evt);
        return;
    end
    fprintf('\n--- EPOCHING %s ---\n', evt);

    % Epoch
    EEG_ep = pop_epoch(EEG, {evt}, epoch_win);

    % Baseline
    EEG_ep = pop_rmbase(EEG_ep, baseline);

    % Artifact rejection
    EEG_ep2 = pop_eegthresh(EEG_ep,1,1:EEG_ep.nbchan, ...
                -reject_amp, reject_amp, epoch_win(1), epoch_win(2), 0,1);
    EEG_ep2 = pop_jointprob(EEG_ep2,1,1:EEG_ep2.nbchan,3,3,0,1);

    fprintf('%s: kept %d / %d epochs\n', evt, EEG_ep2.trials, EEG_ep.trials);

    % Save
    pop_saveset(EEG_ep2, 'filename', fname, 'filepath', outdir);
end
