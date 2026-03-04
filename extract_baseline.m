function baseline = extract_baseline(EEG, time_window)
    % Extract baseline data from EEG structure
    % time_window: [start_time, end_time] in milliseconds
    % Returns baseline data matrix (channels x time points)

    % Convert time window from ms to data points
    srate = EEG.srate;
    start_point = round((time_window(1) / 1000) * srate) + EEG.xmin * srate + 1;
    end_point = round((time_window(2) / 1000) * srate) + EEG.xmin * srate + 1;

    % Extract baseline data
    baseline = EEG.data(:, start_point:end_point, :);
end