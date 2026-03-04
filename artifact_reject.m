function EEG = artifact_reject(EEG)

    % voltage differences of less than 1 ?V within 500 ms intervals
    EEG = pop_artflatline(EEG, 'Channel', 1:60, 'Duration', 500, 'Flag', [1 2], 'Threshold', [-0.5 0.5], 'Twindow', [0 1000]);
    % voltage differences of 300.0 ?V within a trial
    EEG = pop_artmwppth(EEG, 'Channel', 1:60, 'Flag', [1 3], 'Threshold', 300, 'Twindow', [0 1000], 'Windowsize', 200, 'Windowstep', 100);
    % voltage steps greater than 50.0 ?V between sample points
    EEG = pop_artdiff(EEG, 'Channel', 1:60, 'Flag', [1 4], 'Threshold', 50, 'Twindow', [0 1000]);
    EEG = eeg_checkset(EEG);
    EEG = pop_syncroartifacts(EEG, 'Direction', 'bidirectional');