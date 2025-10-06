%% ======================= HELPER: Find channels ===========================
function [ECG, EOGL, EOGU, excludeIdx] = find_aux_channels(EEG)
    ECG = find(strcmpi({EEG.chanlocs.labels},'ECG'),1);
    EOGL = find(strcmpi({EEG.chanlocs.labels},'EOGL'),1);
    EOGU = find(strcmpi({EEG.chanlocs.labels},'EOGU'),1);
    excludeIdx = [ECG, EOGL, EOGU];
    excludeIdx = excludeIdx(~isnan(excludeIdx) & excludeIdx>0);
end
