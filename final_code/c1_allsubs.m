function [status, message] = c1_allsubs(fileNameSET, outSubDir, opts)
% c1_allsubs  Run preprocessing pipeline for a single subject file.
%
% [status, message] = c1_allsubs(fileNameSET, outSubDir, opts)
%
% Inputs:
%   fileNameSET (string) - full path to input .set file
%   outSubDir (string)   - directory where step9_cleaned_final.* will be saved
%   opts (struct, optional)
%       .csv_file - path to CSV defining character event times (default: final_code/the_event_ids.csv)
%       .do_plots - logical, whether to create figures (default: true)
%       .figDir   - path for figures (default: outSubDir/figs)
%
% Outputs:
%   status (logical) - true on success
%   message (string) - informative message on failure/success
%
% Notes:
%   - This function is self-contained; it uses local variables and returns status.
%   - It assumes helper functions step1_gradient_removal, step2a_qrs_detect, ...
%     restore_events, auto_ic_removal, etc. are on the MATLAB path (e.g., in final_code/ or code/).

status = false;
message = '';

if nargin < 3, opts = struct(); end
if ~isfield(opts,'csv_file'), opts.csv_file = fullfile(fileparts(mfilename('fullpath')), 'the_event_ids.csv'); end
if ~isfield(opts,'do_plots'), opts.do_plots = true; end
if ~isfield(opts,'figDir'), opts.figDir = fullfile(outSubDir, 'figs'); end

% Ensure out dir exists
if ~exist(outSubDir,'dir'), mkdir(outSubDir); end
if opts.do_plots && ~exist(opts.figDir,'dir'), mkdir(opts.figDir); end

try
    % --- 0. Load raw ---
    fprintf('[Pipeline] Loading %s\n', fileNameSET);
    EEG0 = load_raw_set(fileNameSET); % user-provided helper
    if isempty(EEG0)
        message = 'load_raw_set returned empty EEG0';
        return;
    end

    % optionally save raw plots
    if opts.do_plots
        try
            save_eeg_plots(EEG0, opts.figDir, '00_raw'); %#ok<NASGU>
        catch
            warning('[Pipeline] Could not save raw plots (continuing).');
        end
    end

    % --- 1. Gradient artifact removal ---
    EEG1 = step1_gradient_removal(EEG0, opts.figDir, 'tp');

    % clear EEG0 since not needed further (local variable only)
    clear EEG0;

    % --- 2a. QRS detection ---
    [EEG2a, QRSch] = step2a_qrs_detect(EEG1, opts.figDir);
    if isempty(QRSch)
        message = 'QRSch index empty after QRS detection';
        return;
    end
    fprintf('[Pipeline] QRS channel: %s\n', EEG2a.chanlocs(QRSch).labels);

    % clear EEG1
    clear EEG1;

    % --- 2b. Pulse artifact removal ---
    EEG2b = step2b_pulse_artifact(EEG2a, opts.figDir);
    clear EEG2a;

    % --- 3. Downsample (store S1 latency reference) ---
    EEG3 = step3_downsample(EEG2b, opts.figDir);
    clear EEG2b;

    % STORE S1 LATENCY (PERMANENT)
    types3 = {EEG3.event.type};
    idx_S1 = find(strcmp(types3, 'S  1'), 1);
    if isempty(idx_S1)
        message = 'S  1 not found in EEG3 (downsampled). Cannot continue.';
        return;
    end
    S1_latency_reference = EEG3.event(idx_S1).latency;
    Fs_reference = EEG3.srate;
    fprintf('[Pipeline] Stored S1 latency = %d samples, Fs = %.1f Hz\n', S1_latency_reference, Fs_reference);

    % --- ADD CHARACTER EVENTS ---
    EEG4 = add_character_events(EEG3, opts.csv_file);   % adds BOY/DOG/MOM/TR events
    % Create canonical reference list (sorted)
    types_ref = {EEG4.event.type};
    EEG_REF_CHAR = types_ref(startsWith(types_ref, {'BOY_','DOG_','MOM_','TR_'}));
    EEG_REF_CHAR = sort(EEG_REF_CHAR);

    % We can clear EEG3 now
    clear EEG3;

    % --- 4. Remove non-EEG channels ---
    EEG5 = step4_remove_noneeg(EEG4, opts.figDir);
    % Check event preservation
    if ~check_event_preservation(EEG4, EEG5, 'Step 4')
        warning('[Pipeline] Event set changed at Step 4. Please inspect step4.set and logs.');
    end

    % EEG4 might still be helpful for debugging, but it's large. Clear to save memory.
    clear EEG4;

    % --- 5. Bandpass ---
    EEG6 = step5_bandpass(EEG5, opts.figDir);
    clear EEG5;

    % --- 6. Bad channels & interpolate (automated) ---
    EEG7 = step6_bad_channels_artifacts(EEG6, opts.figDir);
    clear EEG6;

    % --- 7. Re-reference ---
    EEG8 = step7_reref(EEG7, opts.figDir);
    clear EEG7;

    % --- 8. ICA + ICLabel (compute ICA) ---
    EEG9 = step8_ica_iclabel(EEG8, opts.figDir);
    % clear earlier stages to free memory before ICA
    clear EEG8;

    % --- 9. Auto remove artifact ICs (reconstruct cleaned continuous data) ---
    EEG_clean = auto_ic_removal(EEG9);
    clear EEG9;

    % === FINAL RESTORE STEP (ONLY ONCE) ===
    EEG_final = restore_events(EEG_clean, opts.csv_file, S1_latency_reference, Fs_reference);
    EEG_final = eeg_checkset(EEG_final, 'eventconsistency');

    % Save final restored file
    pop_saveset(EEG_final,'filename','step9_cleaned_final.set', 'filepath', outSubDir);
    % If .fdt exists (for binary storage), save it too (pop_saveset handles .fdt)
    % optionally save final plots
    if opts.do_plots
        try
            save_eeg_plots(EEG_final, opts.figDir, '09_final');
        catch
            warning('[Pipeline] Could not save final plots (continuing).');
        end
    end

    % Clear EEG_clean/EEG_final before final checks to reduce memory (but keep EEG_final for checks)
    if exist('EEG_clean','var'), clear EEG_clean; end

    % === POST-RESTORE VERIFICATION (exact identity check) ===
    types_final = {EEG_final.event.type};
    final_char = types_final(startsWith(types_final, {'BOY_','DOG_','MOM_','TR_'}));
    final_char = sort(final_char);

    if isequal(EEG_REF_CHAR, final_char)
        fprintf('\n[Pipeline] SUCCESS: All character/TR events restored and match reference (n=%d).\n', numel(final_char));
        status = true;
        message = 'OK';
    else
        fprintf('\n[Pipeline] ERROR: Restored character/TR events DO NOT match reference.\n');
        fprintf('Reference unique events: %d | Restored unique events: %d\n', numel(unique(EEG_REF_CHAR)), numel(unique(final_char)));
        missingFromFinal = setdiff(EEG_REF_CHAR, final_char);
        extraInFinal    = setdiff(final_char, EEG_REF_CHAR);
        if ~isempty(missingFromFinal)
            fprintf('MISSING in final:\n'); disp(missingFromFinal');
        end
        if ~isempty(extraInFinal)
            fprintf('EXTRA in final:\n'); disp(extraInFinal');
        end
        message = 'Event restoration mismatch';
        status = false;
    end

    % Final tidy
    clear EEG_final;

catch ME
    status = false;
    message = sprintf('Exception: %s', ME.message);
    fprintf('[Pipeline] EXCEPTION: %s\n', getReport(ME,'basic','hyperlinks','off'));
end

end
