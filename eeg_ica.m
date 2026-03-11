function EEG = eeg_ica(EEG)
    
    EEG = pop_runica(EEG, 'icatype', 'runica', 'reorder', 'on', 'chanind', 1:62);
    
    EEG = eeg_checkset(EEG);