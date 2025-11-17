function EEG = restore_events(EEG, csv_file, S1_latency_reference, Fs_reference)
% RESTORE_EVENTS  Safe restoration of S1 + character events.
%
%  EEG = restore_events(EEG, csv_file, S1_latency_reference, Fs_reference)
%
%  - Rebuilds BOY_**, DOG_**, MOM_**, TR_** from CSV
%  - Recreates S  1 if missing
%  - Uses stored latency for S1 (cannot be lost)
%  - Keeps non-character events (QRS, boundaries, triggers)

fprintf('\n[EventRestore] Rebuilding events from CSV...\n');

% =========================================================
% 0. RESTORE S1 (if missing)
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


% =========================================================
% 1. READ CSV
% =========================================================
T = readtable(csv_file, 'ReadVariableNames', false);

frame   = T.Var1;
time_s  = T.Var2;
b_prev  = T.Var4;   b_next = T.Var5;
d_prev  = T.Var6;   d_next = T.Var7;
m_prev  = T.Var8;   m_next = T.Var9;
comments = T.Var10;
considered = T.Var11;

% Replace NaN with 0
b_prev = zeroNaN(b_prev);  b_next = zeroNaN(b_next);
d_prev = zeroNaN(d_prev);  d_next = zeroNaN(d_next);
m_prev = zeroNaN(m_prev);  m_next = zeroNaN(m_next);


% =========================================================
% 2. KEEP NON-CHARACTER EVENTS
% =========================================================
all_types = {EEG.event.type};
keep_mask = ~startsWith(all_types, {'BOY_','DOG_','MOM_','TR_'});

baseEvents = EEG.event(keep_mask);

% Template with all fields
ev_fields = fieldnames(EEG.event);
blank_vals = cell(size(ev_fields));
template = cell2struct(blank_vals, ev_fields, 1);

newEvents = baseEvents(:).';

added = 0;


% =========================================================
% 3. ADD CHARACTER & COMPOSITE EVENTS
% =========================================================
for r = 1:height(T)
    if ~isempty(considered) && considered(r)==0
        continue;
    end

    latency = round(S1_latency_reference + time_s(r) * Fs_reference);

    if latency < 1 || latency > EEG.pnts
        continue;
    end

    % Add BOY
    newEvents(end+1) = make_event(template, ev_fields, latency, ...
                                  frame(r), time_s(r), comments, r, ...
                                  sprintf('BOY_%d%d', b_prev(r), b_next(r)));

    % Add DOG
    newEvents(end+1) = make_event(template, ev_fields, latency, ...
                                  frame(r), time_s(r), comments, r, ...
                                  sprintf('DOG_%d%d', d_prev(r), d_next(r)));

    % Add MOM
    newEvents(end+1) = make_event(template, ev_fields, latency, ...
                                  frame(r), time_s(r), comments, r, ...
                                  sprintf('MOM_%d%d', m_prev(r), m_next(r)));

    % Composite
    comp = sprintf('TR_B%d%d_D%d%d_M%d%d', ...
                   b_prev(r), b_next(r), ...
                   d_prev(r), d_next(r), ...
                   m_prev(r), m_next(r));

    newEvents(end+1) = make_event(template, ev_fields, latency, ...
                                  frame(r), time_s(r), comments, r, comp);

    added = added + 4;
end

% =========================================================
% 4. SORT & FINALIZE
% =========================================================
[~, idx] = sort([newEvents.latency]);
EEG.event = newEvents(idx);

EEG = eeg_checkset(EEG, 'eventconsistency');

fprintf('[EventRestore] Done. Added %d character events. Total=%d\n', ...
        added, numel(EEG.event));

end


% =========================================================
% Helpers
% =========================================================

function x = zeroNaN(x)
    x(isnan(x)) = 0;
end

function ev = make_event(template, fields, latency, frame, sec, comments, row, evtype)
    ev = template;
    for k = 1:numel(fields)
        f = fields{k};
        switch f
            case 'type'
                ev.type = evtype;
            case 'latency'
                ev.latency = latency;
            case 'duration'
                ev.duration = 0;
            case 'frame'
                ev.frame = frame;
            case 'video_sec'
                ev.video_sec = sec;
            case 'comment'
                ev.comment = safe_comment(comments,row);
            case 'shot_id'
                ev.shot_id = row;
        end
    end
end

function c = safe_comment(col, r)
    if iscell(col)
        try c = col{r}; catch, c = ''; end
    else
        try c = col(r); catch, c = ''; end
        if isnumeric(c), c = num2str(c); end
    end
end
