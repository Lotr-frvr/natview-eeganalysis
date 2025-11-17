function EEG = restore_events(EEG, csv_file, S1_latency_reference, Fs_reference)
% RESTORE_EVENTS  Safe restoration of S1 + character events.
%
%  EEG = restore_events(EEG, csv_file, S1_latency_reference, Fs_reference)
%
%  - Rebuilds BOY_**, DOG_**, MOM_**, TR_** from CSV
%  - Recreates S  1 if missing
%  - Uses stored S1 latency (never depends on current EEG events)
%  - Keeps non-character events (QRS, boundary, triggers)

fprintf('\n[EventRestore] Rebuilding events from CSV...\n');

%% =========================================================
% 0. RESTORE S1 IF MISSING
% =========================================================
types_old = {EEG.event.type};
hasS1 = any(strcmp(types_old, 'S  1'));

if ~hasS1
    fprintf('[EventRestore] S  1 missing → Recreating it.\n');
    
    ev_fields = fieldnames(EEG.event);
    blank_vals = cell(size(ev_fields));
    template = cell2struct(blank_vals, ev_fields);
    
    s1 = template;
    s1.type = 'S  1';
    s1.latency = S1_latency_reference;
    if isfield(s1,'duration'), s1.duration = 0; end
    if isfield(s1,'video_sec'), s1.video_sec = 0; end
    if isfield(s1,'comment'), s1.comment = 'recreated'; end
    
    EEG.event(end+1) = s1;
end


%% =========================================================
% 1. READ CSV
% =========================================================
T = readtable(csv_file, 'ReadVariableNames', false);

frame    = T.Var1;
time_s   = T.Var2;      % seconds column
b_prev   = T.Var4;   b_next = T.Var5;
d_prev   = T.Var6;   d_next = T.Var7;
m_prev   = T.Var8;   m_next = T.Var9;
comments = T.Var10;
considered = T.Var11;

% Replace NaN with 0
b_prev = fixnan(b_prev);    b_next = fixnan(b_next);
d_prev = fixnan(d_prev);    d_next = fixnan(d_next);
m_prev = fixnan(m_prev);    m_next = fixnan(m_next);


%% =========================================================
% 2. KEEP NON-CHARACTER EVENTS
% =========================================================
old = EEG.event;
all_types = {old.type};

keep_mask = ~startsWith(all_types, {'BOY_','DOG_','MOM_','TR_'});
base_events = old(keep_mask);

% Template with all fields
ev_fields = fieldnames(old);
blank = cell(size(ev_fields));
template = cell2struct(blank, ev_fields, 1);

newEvents = base_events;

added = 0;


%% =========================================================
% 3. ADD CHARACTER EVENTS
% =========================================================
for i = 1:height(T)

    if ~isempty(considered) && considered(i) == 0
        continue;
    end

    latency = round(S1_latency_reference + time_s(i) * Fs_reference);

    if latency < 1 || latency > EEG.pnts
        continue;
    end

    % BOY event
    boyType = sprintf('BOY_%d%d', b_prev(i), b_next(i));
    newEvents(end+1) = make_ev(template, ev_fields, latency, ...
            frame(i), time_s(i), comments, i, boyType);

    % DOG event
    dogType = sprintf('DOG_%d%d', d_prev(i), d_next(i));
    newEvents(end+1) = make_ev(template, ev_fields, latency, ...
            frame(i), time_s(i), comments, i, dogType);

    % MOM event
    momType = sprintf('MOM_%d%d', m_prev(i), m_next(i));
    newEvents(end+1) = make_ev(template, ev_fields, latency, ...
            frame(i), time_s(i), comments, i, momType);

    % Composite event
    compType = sprintf('TR_B%d%d_D%d%d_M%d%d', ...
                       b_prev(i), b_next(i), ...
                       d_prev(i), d_next(i), ...
                       m_prev(i), m_next(i));

    newEvents(end+1) = make_ev(template, ev_fields, latency, ...
            frame(i), time_s(i), comments, i, compType);

    added = added + 4;
end


%% =========================================================
% 4. SORT & FINALIZE
% =========================================================
[~, order] = sort([newEvents.latency]);
EEG.event = newEvents(order);

EEG = eeg_checkset(EEG, 'eventconsistency');

fprintf('[EventRestore] DONE — Restored %d character events | Total=%d\n', ...
        added, numel(EEG.event));

end


%% =========================================================
% Helper functions
% =========================================================

function x = fixnan(x)
    x(isnan(x)) = 0;
end

function ev = make_ev(template, fields, latency, frame, sec, comments, row, type)
    ev = template;
    for k = 1:numel(fields)
        f = fields{k};
        switch f
            case 'type'
                ev.type = type;
            case 'latency'
                ev.latency = latency;
            case 'duration'
                ev.duration = 0;
            case 'frame'
                ev.frame = frame;
            case 'video_sec'
                ev.video_sec = sec;
            case 'comment'
                ev.comment = safe_comment(comments, row);
        end
    end
end

function c = safe_comment(comments, row)
    if iscell(comments)
        try c = comments{row}; catch, c = ''; end
    else
        try c = comments(row); catch, c = ''; end
        if isnumeric(c), c = num2str(c); end
    end
end
