function EEG_clean = auto_ic_removal(EEG)

fprintf('\n=== Auto IC Removal Using ICLabel ===\n');

% Ensure ICLabel info exists
if ~isfield(EEG.etc,'ic_classification') || ...
   ~isfield(EEG.etc.ic_classification,'ICLabel')
    EEG = iclabel(EEG);
end

cls = EEG.etc.ic_classification.ICLabel.classifications;
% Order: [Brain, Muscle, Eye, Heart, LineNoise, ChannelNoise, Other]

brain  = cls(:,1);
muscle = cls(:,2);
eye    = cls(:,3);
heart  = cls(:,4);
lineN  = cls(:,5);
chanN  = cls(:,6);

artifact_sum = muscle + eye + heart + lineN + chanN;

% === THRESHOLDS ===
th_eye      = 0.80;
th_muscle   = 0.80;
th_heart    = 0.80;
th_line     = 0.80;
th_channel  = 0.80;

th_brain_min = 0.50;
th_artifact_sum = 0.60;

% === Find bad components ===
badICs = find( (eye > th_eye) | ...
               (muscle > th_muscle) | ...
               (heart > th_heart) | ...
               (lineN > th_line) | ...
               (chanN > th_channel) | ...
               (brain < th_brain_min & artifact_sum > th_artifact_sum) );

fprintf('Auto-removing %d ICs:\n', length(badICs));
disp(badICs(:)');

% === Save topoplots ===
outdir = fullfile('/home/hp/Desktop/natview-eeganalysis/preprocessed/after_first_script/auto_removed_ICs/sub-01');
if ~exist(outdir,'dir'), mkdir(outdir); end

for k = 1:length(badICs)
    ic = badICs(k);
    fig = figure('Visible','off');
    pop_topoplot(EEG, 0, ic, sprintf('IC %d', ic), 0, 'electrodes','off');
    saveas(fig, fullfile(outdir, sprintf('IC_%03d_topomap.png', ic)));
    close(fig);
end

% === Save list ===
writetable(table(badICs), fullfile(outdir,'removed_ICs.csv'));

% === Remove components ===
EEG_clean = pop_subcomp(EEG, badICs, 0);

fprintf('ICA cleaning finished. %d ICs removed.\n', length(badICs));

end
