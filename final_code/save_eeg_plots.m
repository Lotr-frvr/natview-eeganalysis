
%% ======================= HELPER: Save generic figures ====================
function save_eeg_plots(EEG, outdir, tag, twin_sec)
    % Saves 2 figures: (1) 30s time-series; (2) PSD (spectopo)
    if nargin<4 || isempty(twin_sec), twin_sec = 240; end
    ensure_dir(outdir);
    chan = pick_plot_channel(EEG);

    % 1) Time-series (first twin_sec seconds) for selected channel
    fig1 = figure('Visible','off'); 
    Fs = EEG.srate;
    n = min(size(EEG.data,2), round(twin_sec*Fs));
    t = (0:n-1)/Fs;
    plot(t, EEG.data(chan,1:n), 'LineWidth',0.6);
    grid on; xlabel('Time (s)');
    ylabel(sprintf('%s (\\muV)', EEG.chanlocs(chan).labels));
    title(sprintf('%s | Channel %s | %0.1fs window', tag, EEG.chanlocs(chan).labels, twin_sec));
    print(fig1, fullfile(outdir, sprintf('%s_timeseries_%s.png', tag, EEG.chanlocs(chan).labels)), '-dpng','-r150');
    close(fig1);

    % 2) PSD using EEGLAB spectopo
    fig2 = figure('Visible','off');
    try
        [spectra,freqs] = spectopo(EEG.data(chan,:), 0, Fs, 'plot','off'); %#ok<ASGLU>
        plot(freqs, 10*log10(abs(spectra)), 'LineWidth',0.8);
        xlim([0 60]); grid on; xlabel('Frequency (Hz)'); ylabel('Power (dB)');
        title(sprintf('%s | PSD | %s', tag, EEG.chanlocs(chan).labels));
    catch
        % Fallback: pwelch
        [pxx,f] = pwelch(EEG.data(chan,:), hamming(2*Fs), [], [], Fs);
        plot(f, 10*log10(pxx), 'LineWidth',0.8);
        xlim([0 60]); grid on; xlabel('Frequency (Hz)'); ylabel('Power (dB)');
        title(sprintf('%s | PSD (pwelch) | %s', tag, EEG.chanlocs(chan).labels));
    end
    print(fig2, fullfile(outdir, sprintf('%s_psd_%s.png', tag, EEG.chanlocs(chan).labels)), '-dpng','-r150');
    close(fig2);


    

%% ======================= HELPER: Create out dir ==========================
function ensure_dir(d)
    if ~exist(d,'dir'), mkdir(d); end

%% ======================= HELPER: Pick a plot channel =====================
function ch = pick_plot_channel(EEG)
    pref = {'Oz','O1','O2','POz','Pz','Cz'};
    labels = lower(string({EEG.chanlocs.labels}));
    ch = find(ismember(labels, lower(pref)), 1);
    if isempty(ch), ch = size(EEG.data,1); end
