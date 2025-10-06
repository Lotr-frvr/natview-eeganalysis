%% ======================= STEP 1: Gradient removal ========================
function EEG1 = step1_gradient_removal(EEG0, outdir, task_str)
    % Only meaningful for simultaneous (scanner ON) tasks; DME qualifies.
    ensure_dir(outdir);
    save_eeg_plots(EEG0, outdir, '01_gradient_before');

    assert(exist('pop_fmrib_fastr','file')==2, ...
        'FMRIB plugin not found. Install & add to path.');
    % Exclude ECG/EOG when computing artifact template
    [~,~,~,excludeIdx] = find_aux_channels(EEG0);
    if isempty(excludeIdx), excludeIdx = []; end
    EEG1 = pop_fmrib_fastr(EEG0,[],[],[],'R128',1,0,[],[],[],[],excludeIdx,'auto');

    save_eeg_plots(EEG1, outdir, '01_gradient_after');
end

%% ======================= HELPER: Create out dir ==========================
function ensure_dir(d)
    if ~exist(d,'dir'), mkdir(d); end
end
