function EEG = erp_extract(EEG, sub_id, event_type)
    bin_filename = sprintf('./bin_list_%s.txt', event_type);
    if ~isfile(bin_filename)
        error('Bin list file %s not found. Please create the bin list file for event type %s.', bin_filename, event_type);
    end
    EEG = pop_creabasiceventlist(EEG, 'AlphanumericCleaning', 'on', 'BoundaryNumeric', ...
        {-99}, 'BoundaryString', {'boundary'}, 'Eventlist', ['./output/event_list/' sub_id '.txt']);
    EEG = pop_binlister(EEG, 'BDF', bin_filename, 'IndexEL',  ...
        1, 'Voutput', 'EEG');

    EEG = pop_epochbin(EEG, [-500, 1000], 'none');
    
    EEG = eeg_checkset(EEG);
    EEG = pop_exporteegeventlist(EEG , 'Filename',  ['./output/event_list/' sub_id '_' event_type '.txt']);