function EEG1 = step1_gradient_removal(EEG0, outdir, task_str)
    %Only meaningful for simultaneous (scanner ON) tasks; DME qualifies.
    ensure_dir(outdir);
    save_eeg_plots(EEG0, outdir, '01_gradient_before');

    assert(exist('pop_fmrib_fastr','file')==2, ...
        'FMRIB plugin not found. Install & add to path.');
    % Exclude ECG/EOG when computing artifact template
    [~,~,~,excludeIdx] = find_aux_channels(EEG0);
    if isempty(excludeIdx), excludeIdx = []; end
    EEG1 = pop_fmrib_fastr(EEG0,[],[],[],'R128',1,0,[],[],[],[],excludeIdx,'auto');
    % Identify and DELETE THE TIMEPOINTS HERE IF NEEDED
    save_eeg_plots(EEG1, outdir, '01_gradient_after');


    % Check till when the data is greater than 20 microvolts
    % selectedChannels = [1, 2, 3, 4, 5]; % Replace with desired channel indices
    % threshold = 1000; % Threshold in microvolts
    % fprintf('Checking time points where data exceeds %d microvolts:\n', threshold);
    % for ch = selectedChannels
    %    fprintf('Channel %d:\n', ch);
    %    for t = 1:size(EEG1.data, 2)
    %        if abs(EEG1.data(ch, t)) > threshold
    %            fprintf('Time point %d exceeds threshold: %f microvolts\n', t, EEG1.data(ch, t));
    %        end
    %    end
    % end
end

%% ======================= HELPER: Create out dir ==========================
function ensure_dir(d)
    if ~exist(d,'dir'), mkdir(d); end
end
