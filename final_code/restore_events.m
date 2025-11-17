function EEG = restore_events(EEG, csv_file, S1_latency_reference, Fs_reference)
% RESTORE_EVENTS (FINAL CORRECT VERSION)
%
% Completely rebuilds:
%   BOY_xx, DOG_xx, MOM_xx, TR_Bxx_Dxx_Mxx
% from CSV timestamps and transitions.
%
% Should be called *once* AFTER all preprocessing steps
% and BEFORE epoching.

fprintf('\n[EventRestore] Rebuilding all character events from CSV...\n');

%% === 1. Read CSV ===
T = readtable(csv_file);

frame   = T.frame;
seconds = T.seconds;
bprev   = T.boy_prev;  bnext = T.boy_next;
dprev   = T.dog_prev;  dnext = T.dog_next;
mprev   = T.mom_prev;  mnext = T.mom_next;
comments  = T.comments;
considered = T.considered;

% Replace NaN with 0
bprev = fixnan(bprev); bnext = fixnan(bnext);
dprev = fixnan(dprev); dnext = fixnan(dnext);
mprev = fixnan(mprev); mnext = fixnan(mnext);

%% === 2. Keep non-character events (QRS, boundaries, triggers, S1 etc.) ===
old = EEG.event;
all_types = {old.type};

keep_mask = ~startsWith(all_types, {'BOY_','DOG_','MOM_','TR_'});
base_events = old(keep_mask);

% Prepare template with all fields
ev_fields = fieldnames(old);
blank = cell(size(ev_fields));
template = cell2struct(blank, ev_fields, 1);

newEvents = base_events;

added = 0;

%% === 3. Add all CSV-based character events ===
for i = 1:height(T)
    if ~isempty(considered) && considered(i)==0
        continue; % skip unconsidered events
    end

    % compute latency (sample index)
    latency = round(S1_latency_reference + seconds(i)*Fs_reference);

    if latency < 1 || latency > EEG.pnts
        continue;
    end

    % BOY
    evType = sprintf('BOY_%d%d', bprev(i), bnext(i));
    newEvents(end+1) = make_ev(template, ev_fields, latency, ...
                               frame(i), seconds(i), comments, i, evType);

    % DOG
    evType = sprintf('DOG_%d%d', dprev(i), dnext(i));
    newEvents(end+1) = make_ev(template, ev_fields, latency, ...
                               frame(i), seconds(i), comments, i, evType);

    % MOM
    evType = sprintf('MOM_%d%d', mprev(i), mnext(i));
    newEvents(end+1) = make_ev(template, ev_fields, latency, ...
                               frame(i), seconds(i), comments, i, evType);

    % COMPOSITE
    compType = sprintf('TR_B%d%d_D%d%d_M%d%d', ...
                       bprev(i), bnext(i), ...
                       dprev(i), dnext(i), ...
                       mprev(i), mnext(i));
    newEvents(end+1) = make_ev(template, ev_fields, latency, ...
                               frame(i), seconds(i), comments, i, compType);

    added = added + 4;
end

%% === 4. Sort events by latency ===
[~, order] = sort([newEvents.latency]);
EEG.event = newEvents(order);

EEG = eeg_checkset(EEG, 'eventconsistency');

fprintf('[EventRestore] DONE — Restored %d character events | Total events = %d\n', ...
        added, numel(EEG.event));

end

%% === Helper functions ===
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
