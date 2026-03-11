function EEG = edit_event(EEG, event)
event_list = [EEG.event.type];

if ischar(event_list)
    EEG.event.type = cellfun(@str2num, EEG.event.type);
    event_list = [EEG.event.type];
end

if ~ischar(event) && ~isstring(event)
    error('Input "event" must be a character vector or string.');
end
event = char(event);

new_triggers.decision = [101, 102, 103, 104, 105];
new_triggers.response = [201, 202, 203, 204, 205, 206, 207, 208, 209, 210];
new_triggers.feedback = [301, 302, 303, 304, 305, 306, 307, 308, 309, 310];

marker_list.decision = {[81, 82, 83], 55;
                        [51, 52, 53], 88;
                        [71, 72, 73], 89;
                        [41, 42, 43], 88;
                        [61, 62, 63], 89}; 

marker_list.response = {[81, 82, 83], 38;
                        [81, 82, 83], 48;
                        [51, 52, 53], 11;
                        [51, 52, 53], 12;
                        [71, 72, 73], 16;
                        [71, 72, 73], 26;
                        [41, 42, 43], 11;
                        [41, 42, 43], 12;
                        [61, 62, 63], 16;
                        [61, 62, 63], 26};

marker_list.feedback = {[81, 82, 83], 65;
                        [81, 82, 83], 75;
                        [51, 52, 53], 99;
                        [51, 52, 53], 98;
                        [71, 72, 73], 97;
                        [71, 72, 73], 96;
                        [41, 42, 43], 99;
                        [41, 42, 43], 98;
                        [61, 62, 63], 97;
                        [61, 62, 63], 96};

if ~isfield(marker_list, event) || ~isfield(new_triggers, event)
    error('Unsupported event type: %s. Use decision/response/feedback.', event);
end

rules = marker_list.(event);
mapped_triggers = new_triggers.(event);
n_events = length(event_list);
replaced_idx = false(1, n_events);
max_cross_events = 5;

for i = 1:n_events
    for j = 1:size(rules, 1)
        start_codes = rules{j, 1};
        end_code = rules{j, 2};

        if ismember(event_list(i), start_codes)
            search_end = min(i + max_cross_events, n_events);
            for k = (i + 1):search_end
                if ~replaced_idx(k) && event_list(k) == end_code
                    % Directly replace the original end event with the new code.
                    EEG.event(k).type = mapped_triggers(j);
                    event_list(k) = mapped_triggers(j);
                    replaced_idx(k) = true;
                    break;
                end
            end
        end
    end
end

EEG = eeg_checkset(EEG, 'eventconsistency');