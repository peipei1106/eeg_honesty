function EEG = eeg_ica(EEG)
    threshold = [0 0; 0.9 1; 0.9 1; 0 0; 0 0; 0.9 1; 0 0];
    EEG = pop_runica(EEG, 'icatype', 'runica', 'reorder', 'on', 'chanind', 1:62);
    EEG = iclabel(EEG);
    EEG = pop_icflag(EEG, threshold);
    EEG = eeg_checkset(EEG);