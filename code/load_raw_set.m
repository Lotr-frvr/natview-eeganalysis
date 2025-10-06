%% ======================= HELPER: Load raw ================================
function EEG = load_raw_set(fileNameSET)
    assert(exist(fileNameSET,'file')==2, 'SET file not found:\n%s', fileNameSET);
    EEG = pop_loadset(fileNameSET);
    EEG.data = double(EEG.data);
end