% run_all_subjects_preprocessing.m
% Driver: loops over dataset/sub-*/ses-01/eeg and runs c1_allsubs() for each matching *tp*.set
%
% Assumes: final_code/c1_allsubs.m exists and is on the path (we add final_code to path).
%
% Usage: just run this script from the project root.

clear; clc;
scriptDir = fileparts(mfilename('fullpath'));
projectRoot = scriptDir;

% helper
ensure_dir = @(d) (exist(d,'dir') || mkdir(d));

% directories
dsPattern = fullfile(projectRoot, 'dataset', 'sub-*', 'ses-01', 'eeg');
eegDirs = dir(dsPattern);

finalCollectDir = fullfile(projectRoot, 'preprocessed', 'all_subjects_step9');
ensure_dir(finalCollectDir);

% Make sure pipeline is on path
pipelineDir = fullfile(projectRoot, 'final_code');
if ~exist(pipelineDir,'dir')
    error('Expected final_code/ directory at %s', pipelineDir);
end
addpath(pipelineDir);

% Init EEGLAB once (nogui preferred for batch)
try
    eeglab('nogui'); % if GUI is not desired
catch
    % fallback to plain eeglab
    try
        eeglab;
    catch
        warning('Could not start EEGLAB. Ensure EEGLAB is installed and on MATLAB path.');
    end
end

fprintf('[Batch] Found %d eeg subject directories.\n', numel(eegDirs));

for k = 1:numel(eegDirs)
    eegDir = fullfile(eegDirs(k).folder, eegDirs(k).name);
    sets = dir(fullfile(eegDir, '*tp*.set')); % match *tp*.set only
    if isempty(sets)
        fprintf('[Batch] No ''*tp*.set'' files found in %s — skipping subject.\n', eegDir);
        continue;
    end

    for s = 1:numel(sets)
        setFile = fullfile(sets(s).folder, sets(s).name);

        % derive subID robustly
        m = regexp(setFile, 'sub-\d+', 'match', 'once');
        if isempty(m)
            parts = strsplit(eegDir, filesep);
            idx = find(startsWith(parts, 'sub-'), 1);
            if ~isempty(idx), m = parts{idx}; else m = sprintf('sub-%02d', k); end
        end
        subID = m;

        % If final set already collected, skip to allow resume
        collectedName = fullfile(finalCollectDir, sprintf('%s_step9_cleaned_final.set', subID));
        if exist(collectedName, 'file')
            fprintf('[Batch] Final set already exists for %s — skipping\n', subID);
            continue;
        end
        % Extract subject number and skip if < 18
        subNum = str2double(regexp(subID, '\d+', 'match', 'once'));
        if ~isnan(subNum) && subNum < 18
            fprintf('[Batch] Skipping %s (subject number < 18)\n', subID);
            continue;
        end
        fprintf('\n[Batch] Processing %s → %s\n', subID, setFile);

        % prepare out dir for subject (pipeline will create if needed)
        outSubDir = fullfile(projectRoot, 'preprocessed', 'after_first_script', subID);
        ensure_dir(outSubDir);

        % csv file expected in final_code
        csv_file = fullfile(pipelineDir, 'the_event_ids.csv');

        try
            % Call the pipeline function (returns status + message)
            % Arguments: (fileNameSET, outSubDir, 'csv_file', csv_file, 'do_plots', false)
            opts = struct('csv_file', csv_file, 'do_plots', false, 'figDir', fullfile(projectRoot,'preprocessed','figs',subID));
            [status, msg] = c1_allsubs(setFile, outSubDir, opts);
            if ~status
                fprintf('[Batch] Pipeline reported failure for %s: %s\n', subID, msg);
                continue;
            end
        catch ME
            fprintf('[Batch] ERROR processing %s: %s\n', subID, ME.message);
            fprintf('         Stack: %s\n', getReport(ME,'basic','hyperlinks','off'));
            continue;
        end

        % verify final files exist and copy to finalCollectDir
        srcSet = fullfile(outSubDir, 'step9_cleaned_final.set');
        srcFdt = fullfile(outSubDir, 'step9_cleaned_final.fdt');

        if ~exist(srcSet,'file')
            fprintf('[Batch] Final set not found for %s (expected %s). Skipping copy.\n', subID, srcSet);
            continue;
        end

        destSet = fullfile(finalCollectDir, sprintf('%s_step9_cleaned_final.set', subID));
        copyfile(srcSet, destSet);
        if exist(srcFdt,'file')
            destFdt = fullfile(finalCollectDir, sprintf('%s_step9_cleaned_final.fdt', subID));
            copyfile(srcFdt, destFdt);
        end

        fprintf('[Batch] Saved final cleaned dataset for %s → %s\n', subID, finalCollectDir);

        % Remove per-subject intermediate directory to conserve space (optional)
        try
            rmdir(outSubDir, 's');
            fprintf('[Batch] Removed intermediate files for %s to save space.\n', subID);
        catch
            warning('[Batch] Could not remove %s — please remove manually if needed.', outSubDir);
        end

    end
end

fprintf('\n[Batch] All done. Final sets collected in: %s\n', finalCollectDir);
