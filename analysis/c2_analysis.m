%% ============================================================
%   RE-IDENTIFICATION ANALYSIS: EVENT SUMMARY + EPOCHING
%   Works on cleaned data: step9_cleaned_final.set
% ============================================================

clear; clc;

%% === Load cleaned EEG ===
EEG = pop_loadset('filename','step9_cleaned_final.set', ...
    'filepath','~/Desktop/natview-eeganalysis/preprocessed/after_first_script/sub-01/');


fprintf('\nLoaded: %d chans | %d Hz | %d events\n', ...
    EEG.nbchan, EEG.srate, length(EEG.event));

types = {EEG.event.type};
lat   = [EEG.event.latency];

%%   1. PRINT ALL EVENT TYPES
fprintf('\n=== ALL EVENT TYPES PRESENT IN EEG ===\n');
disp(unique(types)')


%% Helper for extracting transitions

isTR  = cellfun(@(x) ischar(x) && startsWith(x, 'TR_'), types);
TR_types = types(isTR);
TR_lat   = lat(isTR);

% Parse TR_B01_D00_M00 format - extract the digits after each letter
getB = @(s) extractCode(s, 'B');
getD = @(s) extractCode(s, 'D');
getM = @(s) extractCode(s, 'M');

%% ============================================================
%   FIND PURE REAPPEARANCE EVENTS
% ============================================================

PURE_BOY_lat = []; PURE_DOG_lat = []; PURE_MOM_lat = [];

for i = 1:numel(TR_types)
    B = getB(TR_types{i});
    D = getD(TR_types{i});
    M = getM(TR_types{i});

    % PURE BOY: B = 01 and others NOT = 01
    if strcmp(B,'01') && ~strcmp(D,'01') && ~strcmp(M,'01')
        PURE_BOY_lat(end+1) = TR_lat(i);
    end

    % PURE DOG
    if strcmp(D,'01') && ~strcmp(B,'01') && ~strcmp(M,'01')
        PURE_DOG_lat(end+1) = TR_lat(i);
    end

    % PURE MOM
    if strcmp(M,'01') && ~strcmp(B,'01') && ~strcmp(D,'01')
        PURE_MOM_lat(end+1) = TR_lat(i);
    end
end

fprintf('\n=== PURE COUNTS ===\n');
fprintf('PURE_BOY = %d\n', numel(PURE_BOY_lat));
fprintf('PURE_DOG = %d\n', numel(PURE_DOG_lat));
fprintf('PURE_MOM = %d\n', numel(PURE_MOM_lat));

%% ============================================================
%   FIND CONTROL CONDITIONS (00 and 11)
% ============================================================

% Initialize arrays
BOY00_lat = []; BOY11_lat = [];
DOG00_lat = []; DOG11_lat = [];
MOM00_lat = []; MOM11_lat = [];

% Extract for each TR event
for i = 1:numel(TR_types)
    B = getB(TR_types{i});
    D = getD(TR_types{i});
    M = getM(TR_types{i});
    
    % BOY conditions
    if strcmp(B, '00'), BOY00_lat(end+1) = TR_lat(i); end
    if strcmp(B, '11'), BOY11_lat(end+1) = TR_lat(i); end
    
    % DOG conditions
    if strcmp(D, '00'), DOG00_lat(end+1) = TR_lat(i); end
    if strcmp(D, '11'), DOG11_lat(end+1) = TR_lat(i); end
    
    % MOM conditions
    if strcmp(M, '00'), MOM00_lat(end+1) = TR_lat(i); end
    if strcmp(M, '11'), MOM11_lat(end+1) = TR_lat(i); end
end

fprintf('\n=== CONTROL COUNTS ===\n');
fprintf('BOY00=%d | BOY11=%d\n', numel(BOY00_lat), numel(BOY11_lat));
fprintf('DOG00=%d | DOG11=%d\n', numel(DOG00_lat), numel(DOG11_lat));
fprintf('MOM00=%d | MOM11=%d\n', numel(MOM00_lat), numel(MOM11_lat));


%% ============================================================
%  ADD EPOCH MARKERS INTO EEG
% ============================================================
% add new event types PURE_BOY etc. so pop_epoch works cleanly

% Get template structure from existing events
if ~isempty(EEG.event)
    template = EEG.event(1);
    fieldNames = fieldnames(template);
end

addmarker = @(latencies, label) addMarkerEvents(latencies, label, template, fieldNames);

newEvents = [];
newEvents = [newEvents, addmarker(PURE_BOY_lat,'PURE_BOY')];
newEvents = [newEvents, addmarker(BOY00_lat,'BOY_00_EVT')];
newEvents = [newEvents, addmarker(BOY11_lat,'BOY_11_EVT')];

newEvents = [newEvents, addmarker(PURE_DOG_lat,'PURE_DOG')];
newEvents = [newEvents, addmarker(DOG00_lat,'DOG_00_EVT')];
newEvents = [newEvents, addmarker(DOG11_lat,'DOG_11_EVT')];

newEvents = [newEvents, addmarker(PURE_MOM_lat,'PURE_MOM')];
newEvents = [newEvents, addmarker(MOM00_lat,'MOM_00_EVT')];
newEvents = [newEvents, addmarker(MOM11_lat,'MOM_11_EVT')];

if ~isempty(newEvents)
    EEG.event = [EEG.event, newEvents];
end


%% --- Remove boundary events introduced by preprocessing (recommended) ---
% Many preprocessing steps add short discontinuities marked as 'boundary'.
% Removing them before epoching prevents empty-epoch issues.
isb = strcmp({EEG.event.type}, 'boundary');
nBound = sum(isb);
if nBound > 0
    fprintf('\n[Pipeline] Removing %d ''boundary'' events before epoching...\n', nBound);
    EEG.event(isb) = [];
    EEG = eeg_checkset(EEG,'eventconsistency');
end

%% ============================================================
%   EPOCHING PARAMETERS
% ============================================================

epoch_win = [-1.0 1.0];
baseline  = [-500 -100];   % your chosen baseline
reject_amp = 120;          % microvolt limit
outdir = fullfile('.', 'epochs', 'sub-01'); % sub-01 here so for all subs chnage here
if ~exist(outdir,'dir'), mkdir(outdir); end

%% ============================================================
%   RUN EPOCHING FOR ALL 9 CONDITIONS
% ============================================================

conditions = {
    'PURE_BOY',   'ep_PURE_BOY.set';
    'BOY_11_EVT', 'ep_BOY_11.set';
    'BOY_00_EVT', 'ep_BOY_00.set';
    'PURE_DOG',   'ep_PURE_DOG.set';
    'DOG_11_EVT', 'ep_DOG_11.set';
    'DOG_00_EVT', 'ep_DOG_00.set';
    'PURE_MOM',   'ep_PURE_MOM.set';
    'MOM_11_EVT', 'ep_MOM_11.set';
    'MOM_00_EVT', 'ep_MOM_00.set';
};

for c = 1:size(conditions, 1)
    evt = conditions{c, 1};
    fname = conditions{c, 2};
    
    fprintf('\n--- EPOCHING %s ---\n', evt);
    
    try
        % Epoch the data
        EEG_ep = pop_epoch(EEG, {evt}, epoch_win);
        
        if EEG_ep.trials == 0
            fprintf('No epochs found for %s → skipping.\n', evt);
            continue;
        end
        
        fprintf('Created %d epochs for %s\n', EEG_ep.trials, evt);
        
        % Remove baseline
        EEG_ep = pop_rmbase(EEG_ep, baseline);
        
        % Reject epochs with extreme values
        EEG_ep = pop_eegthresh(EEG_ep, 1, 1:EEG_ep.nbchan, ...
            -reject_amp, reject_amp, epoch_win(1), epoch_win(2), 0, 1);
        
        if EEG_ep.trials == 0
            fprintf('All epochs rejected for %s → skipping save.\n', evt);
            continue;
        end
        
        fprintf('After rejection: %d epochs remain\n', EEG_ep.trials);
        
        % Save
        EEG_ep = pop_saveset(EEG_ep, 'filename', fname, 'filepath', outdir);
        fprintf('Saved: %s\n', fullfile(outdir, fname));
        
    catch ME
        fprintf('ERROR epoching %s: %s\n', evt, ME.message);
        continue;
    end
end

fprintf('\n=== ALL EPOCHS GENERATED ===\n');

%% ============================================================
%   HELPER FUNCTIONS
% ============================================================
function code = extractCode(s, letter)
    % Extract 2-digit code after letter in format TR_B01_D00_M00
    % Find position of letter followed by digits
    pattern = [letter '(\d{2})'];
    match = regexp(s, pattern, 'tokens');
    if ~isempty(match)
        code = match{1}{1};
    else
        code = '';
    end
end

function events = addMarkerEvents(latencies, label, template, fieldNames)
    % Create new events matching the structure of existing events
    events = [];
    for i = 1:numel(latencies)
        newEvent = template;
        % Set the key fields
        newEvent.type = label;
        newEvent.latency = latencies(i);
        if isfield(newEvent, 'duration')
            newEvent.duration = 0;
        end
        % Clear optional fields that may not apply
        if isfield(newEvent, 'urevent')
            newEvent.urevent = [];
        end
        events = [events, newEvent];
    end
end