function baseline = extract_baseline(EEG, time_window)
    % Extract baseline data from EEG structure
    % time_window: [start_time, end_time] in milliseconds
    % Output: baseline data matrix (trials x channels)

    % Find the closest time points in EEG.times for the time window
    % This correctly handles negative time values (e.g., [-500, 0])
    [~, start_point] = min(abs(EEG.times - time_window(1)));
    [~, end_point] = min(abs(EEG.times - time_window(2)));

    % Extract baseline data
    baseline = mean(EEG.data(:, start_point:end_point, :), 2); % average over time points in baseline window
    baseline = permute(baseline, [2, 3, 1]); % rearrange to time x trial x channel
    baseline = squeeze(baseline); % squeeze to trials x channels
end