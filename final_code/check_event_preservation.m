function ok = check_event_preservation(refEEG, newEEG, label)
% CHECK_EVENT_PRESERVATION
% Ensures that:
%   - Number of character events remains same
%   - S  1 exists
%   - TR_ events preserved
%   - BOY_, DOG_, MOM_ events preserved

fprintf('\n[EventCheck] Checking events after %s...\n', label);

ref_types = {refEEG.event.type};
new_types = {newEEG.event.type};

% --- Check S 1 exists ---
if ~any(strcmp(new_types,'S  1'))
    fprintf('[EventCheck] WARNING: S  1 is missing after %s\n', label);
    ok = false; return;
end

% --- Count mismatch ---
if sum(startsWith(ref_types,'BOY_')|startsWith(ref_types,'DOG_')| ...
       startsWith(ref_types,'MOM_')|startsWith(ref_types,'TR_')) ~= ...
   sum(startsWith(new_types,'BOY_')|startsWith(new_types,'DOG_')| ...
       startsWith(new_types,'MOM_')|startsWith(new_types,'TR_'))

    fprintf('[EventCheck] Character event count mismatch after %s\n', label);
    ok = false; return;
end

fprintf('[EventCheck] OK after %s\n', label);
ok = true;
end
