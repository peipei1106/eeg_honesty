function baseline = extract_baseline(EEG, time_window)
    % Extract baseline data from EEG structure
    % time_window: [start_time, end_time] in milliseconds
    % Output: baseline data matrix (trials x channels)

    % Convert time window from ms to data points
    srate = EEG.srate;
    start_point = round((time_window(1) / 1000) * srate) + EEG.xmin * srate + 1;
    end_point = round((time_window(2) / 1000) * srate) + EEG.xmin * srate + 1;

    % Extract baseline data
    baseline = mean(EEG.data(:, start_point:end_point, :), 2); % average over time points in baseline window
    baseline = permute(baseline, [2, 1, 3]); % rearrange to trial x channel
end