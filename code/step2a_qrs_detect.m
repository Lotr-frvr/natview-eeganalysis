
%% ======================= STEP 2a: QRS detection ==========================
function [EEG2a, QRSch] = step2a_qrs_detect(EEG1, outdir)
    ensure_dir(outdir);
    save_eeg_plots(EEG1, outdir, '02a_qrs_before');

    assert(exist('pop_fmrib_qrsdetect','file')==2, 'FMRIB plugin missing.');
    [ECG, ~, ~, ~] = find_aux_channels(EEG1);
    try
        if ~isempty(ECG)
            EEG2a = pop_fmrib_qrsdetect(EEG1, ECG, 'QRS','no');
            QRSch = ECG;
        else
            error('No ECG channel; try fallback'); %#ok<SPERR>
        end
    catch
        % Fallback: scan across EEG channels and choose the mode of QRS counts
        nC = EEG1.nbchan; counts = zeros(nC,1); bad = false(nC,1);
        for c=1:nC
            try
                tmp = pop_fmrib_qrsdetect(EEG1, c, 'QRS','no');
                [lat,~] = extract_eventLatency(tmp, 'QRS');
                counts(c) = numel(lat);
            catch
                bad(c) = true;
            end
        end
        valid = counts>0 & ~bad;
        assert(any(valid), 'QRS detection failed on all channels.');
        QRSch = mode_index(counts(valid), find(valid));
        EEG2a = pop_fmrib_qrsdetect(EEG1, QRSch, 'QRS','no');
    end

    % Extra figure: ECG (or chosen channel) with QRS markers over 10 s
    save_qrs_overlay_figure(EEG2a, outdir, QRSch, 10);
    save_eeg_plots(EEG2a, outdir, '02a_qrs_after');


function idx = mode_index(values, indices)
    % Return index in 'indices' whose value is mode (break ties by nearest to median)
    v = values(:);
    [m, f] = mode(v); %#ok<ASGLU>
    if sum(v==m) >= 3
        idx = indices(find(v==m,1,'first'));
    else
        [~,ord] = sort(abs(v - median(v)));
        idx = indices(ord(1));
    end


function save_qrs_overlay_figure(EEG, outdir, ch, winSec)
    if nargin<4, winSec=10; end
    fig = figure('Visible','off'); hold on;
    Fs = EEG.srate;
    n = min(size(EEG.data,2), round(winSec*Fs));
    t = (0:n-1)/Fs;
    plot(t, EEG.data(ch,1:n), 'LineWidth',0.6);
    [lat,~] = extract_eventLatency(EEG, 'QRS');
    lat = lat(lat<=n); % within window
    yl = ylim;
    for k=1:numel(lat)
        x = (lat(k)-1)/Fs;
        plot([x x], yl, 'r-','LineWidth',0.6);
    end
    ylim(yl);
    grid on; xlabel('Time (s)');
    ttl = sprintf('QRS overlay | channel %s | %ds', EEG.chanlocs(ch).labels, winSec);
    title(ttl);
    print(fig, fullfile(outdir, sprintf('02a_qrs_overlay_%s.png', EEG.chanlocs(ch).labels)), '-dpng','-r150');
    close(fig);

function ensure_dir(d)
    if ~exist(d,'dir'), mkdir(d); end
