%% ======================= UTIL: Extract event latencies ===================
function [eventLatency,event_idx] = extract_eventLatency(EEG,eventType)
    X = false(numel(EEG.event),1);
    eventLatency = zeros(numel(EEG.event),1);
    for ii = 1:numel(EEG.event)
        if ischar(EEG.event(ii).type) && strcmpi(EEG.event(ii).type,eventType)
            X(ii) = true;
            eventLatency(ii) = EEG.event(ii).latency;
        end
    end
    eventLatency = eventLatency(X);
    event_idx = find(X);
end
