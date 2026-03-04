function EEG = erp_extract(EEG, sub_id)
    EEG = pop_creabasiceventlist(EEG, 'AlphanumericCleaning', 'on', 'BoundaryNumeric', ...
        {-99}, 'BoundaryString', {'boundary'}, 'Eventlist', ['./output/event_list/' sub_id '.txt']);
    EEG = pop_binlister(EEG, 'BDF', './bin_list.txt', 'IndexEL',  ...
        1, 'Voutput', 'EEG');
    EEG = pop_epochbin(EEG, [-500, 1000], [-200, 0]);
    EEG = eeg_checkset(EEG);
    EEG = pop_exporteegeventlist(EEG , 'Filename',  ['./output/event_list/' sub_id '.txt']);