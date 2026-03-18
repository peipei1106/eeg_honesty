function EEG = add_mark(EEG)
    % Add a new event type (ending) at 1500 ms after feedback events
    % EEG: EEGLAB structure containing EEG data and events
    % output: EEG structure with new ending events added

    % new markers should be defined based on preceding feedback events
    % preceding markers: 65, 97, 99 - gain feedback, 75, 96, 98 - loss feedback
    % new markers: 4 - gain ending, 5 - loss ending

    gain_feedback = [65, 97, 99];
    loss_feedback = [75, 96, 98];
    delay_samples = round(1.5 * EEG.srate);

    n_events = numel(EEG.event);
    new_events = EEG.event([]);

    for i = 1:n_events
        event_type = EEG.event(i).type;
        if ischar(event_type) || isstring(event_type)
            event_type = str2double(event_type);
        end

        if ismember(event_type, gain_feedback)
            ending_type = 4;
        elseif ismember(event_type, loss_feedback)
            ending_type = 5;
        else
            continue;
        end

        new_event = EEG.event(i);
        new_event.type = ending_type;
        new_event.latency = EEG.event(i).latency + delay_samples;
        if isfield(new_event, 'duration')
            new_event.duration = 0;
        end

        new_events(end + 1) = new_event;
    end

    if ~isempty(new_events)
        EEG.event = [EEG.event, new_events];
        [~, sort_idx] = sort([EEG.event.latency]);
        EEG.event = EEG.event(sort_idx);
    end

    EEG = eeg_checkset(EEG, 'eventconsistency');
end