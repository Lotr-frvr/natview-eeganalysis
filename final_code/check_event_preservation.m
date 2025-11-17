function ok = check_event_preservation(refEEG, newEEG, label)
% CHECK_EVENT_PRESERVATION (FINAL CORRECT VERSION)
%
% Verifies if ALL character-related events (BOY_, DOG_, MOM_, TR_)
% are still present AFTER a preprocessing step.
%
% This version checks *exact identity*, not just count.

fprintf('\n[EventCheck] Checking events after %s...\n', label);

ref_types = {refEEG.event.type};
new_types = {newEEG.event.type};

% extract character events only
ref_char = ref_types(startsWith(ref_types, {'BOY_','DOG_','MOM_','TR_'}));
new_char = new_types(startsWith(new_types, {'BOY_','DOG_','MOM_','TR_'}));

% sort for comparison
ref_sorted = sort(ref_char);
new_sorted = sort(new_char);

% direct comparison
if ~isequal(ref_sorted, new_sorted)
    fprintf('[EventCheck] Mismatch detected after %s — character events changed.\n', label);
    ok = false;
    return;
end

% ensure S1 exists
if ~any(strcmp(new_types,'S  1'))
    fprintf('[EventCheck] WARNING: S  1 is missing after %s\n', label);
    ok = false;
    return;
end

fprintf('[EventCheck] OK — all character events preserved after %s\n', label);
ok = true;

end
