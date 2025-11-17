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

%% --- EXTRACT ONLY TR COMPOSITIE LABELS ---
isTR = startsWith(types, 'TR_');
TR_types = types(isTR);
TR_lat   = lat(isTR);

getB = @(s) s(4:5);    % characters 4-5   (BOY)
getD = @(s) s(8:9);    % characters 8-9   (DOG)
getM = @(s) s(12:13);  % characters 12-13 (MOM)

%% --- IDENTIFY PURE BOY ---
boy_pure_lat = [];

for i = 1:numel(TR_types)
    B = getB(TR_types{i});
    D = getD(TR_types{i});
    M = getM(TR_types{i});
    
    if strcmp(B,'01') && ~strcmp(D,'01') && ~strcmp(M,'01')
        boy_pure_lat(end+1) = TR_lat(i);
    end
end

fprintf('PURE BOY_01 trials: %d\n', numel(boy_pure_lat));

%% --- IDENTIFY PURE DOG ---
dog_pure_lat = [];

for i = 1:numel(TR_types)
    B = getB(TR_types{i});
    D = getD(TR_types{i});
    M = getM(TR_types{i});
    
    if strcmp(D,'01') && ~strcmp(B,'01') && ~strcmp(M,'01')
        dog_pure_lat(end+1) = TR_lat(i);
    end
end

fprintf('PURE DOG_01 trials: %d\n', numel(dog_pure_lat));

%% --- IDENTIFY PURE MOM ---
mom_pure_lat = [];

for i = 1:numel(TR_types)
    B = getB(TR_types{i});
    D = getD(TR_types{i});
    M = getM(TR_types{i});
    
    if strcmp(M,'01') && ~strcmp(B,'01') && ~strcmp(D,'01')
        mom_pure_lat(end+1) = TR_lat(i);
    end
end

fprintf('PURE MOM_01 trials: %d\n', numel(mom_pure_lat));

%% --- ADD NEW EVENTS FOR EEPOCHING ---
for k = 1:numel(boy_pure_lat)
    EEG.event(end+1).type = 'PURE_BOY';
    EEG.event(end).latency = boy_pure_lat(k);
end
for k = 1:numel(dog_pure_lat)
    EEG.event(end+1).type = 'PURE_DOG';
    EEG.event(end).latency = dog_pure_lat(k);
end
for k = 1:numel(mom_pure_lat)
    EEG.event(end+1).type = 'PURE_MOM';
    EEG.event(end).latency = mom_pure_lat(k);
end

%% --- IDENTIFY CONTROL CONDITIONS ---
boy_00_lat = TR_lat(strcmp(cellfun(getB,TR_types,'UniformOutput',false),'00'));
boy_11_lat = TR_lat(strcmp(cellfun(getB,TR_types,'UniformOutput',false),'11'));

fprintf('BOY_11: %d | BOY_00: %d\n', numel(boy_11_lat), numel(boy_00_lat));

for k = 1:numel(boy_11_lat)
    EEG.event(end+1).type = 'BOY_11_EVT';
    EEG.event(end).latency = boy_11_lat(k);
end

for k = 1:numel(boy_00_lat)
    EEG.event(end+1).type = 'BOY_00_EVT';
    EEG.event(end).latency = boy_00_lat(k);
end

EEG = eeg_checkset(EEG,'eventconsistency');

%% --- EPOCHING AND BASELINE CORRECTION FOR BOY ---
epoch_win = [-1.0 1.0];
baseline = [-500 -100];

EEG_boy = pop_epoch(EEG, {'PURE_BOY'}, epoch_win);
EEG_boy = pop_rmbase(EEG_boy, baseline);
pop_saveset(EEG_boy,'filename','ep_PURE_BOY.set','filepath','./epochs/sub-01/');

EEG_boy11 = pop_epoch(EEG, {'BOY_11_EVT'}, epoch_win);
EEG_boy11 = pop_rmbase(EEG_boy11, baseline);
pop_saveset(EEG_boy11,'filename','ep_BOY_11.set','filepath','./epochs/sub-01/');

EEG_boy00 = pop_epoch(EEG, {'BOY_00_EVT'}, epoch_win);
EEG_boy00 = pop_rmbase(EEG_boy00, baseline);
pop_saveset(EEG_boy00,'filename','ep_BOY_00.set','filepath','./epochs/sub-01/');
