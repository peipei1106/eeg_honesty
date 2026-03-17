function EEG = artifact_reject(EEG)

    % flat line
    % EEG = pop_artflatline(EEG, 'Channel', 1:60, 'Duration', 500, 'Flag', [1 2], 'Threshold', [-0.5 0.5], 'Twindow', [0 1000]);
    % moving window peak-to-peak
    EEG = pop_artmwppth(EEG, 'Channel', 1:60, 'Flag', [1 2], 'Threshold', 100, 'Twindow', [0 1000], 'Windowsize', 200, 'Windowstep', 100);
    % voltage steps greater than 30.0 ?V between sample points
    EEG = pop_artdiff(EEG, 'Channel', 1:60, 'Flag', [1 3], 'Threshold', 30, 'Twindow', [0 1000]);
    % simple voltage extreme values
    EEG = pop_artextval(EEG, 'Channel', 1:60, 'Flag', [1 4], 'Threshold', [-200 200], 'Twindow', [0 1000]);
    EEG = eeg_checkset(EEG);
    EEG = pop_syncroartifacts(EEG, 'Direction', 'bidirectional');