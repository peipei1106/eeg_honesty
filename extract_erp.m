function EEG = extract_erp(EEG, sub_id, event_type, latency)
    output_path = ['./output/' sub_id '/'];
    if ~exist(output_path, 'dir')
        mkdir(output_path);
    end
    bin_filename = sprintf('./bin_list_%s.txt', event_type);
    if ~isfile(bin_filename)
        error('Bin list file %s not found. Please create the bin list file for event type %s.', bin_filename, event_type);
    end
    EEG = pop_creabasiceventlist(EEG, 'AlphanumericCleaning', 'on', 'BoundaryNumeric', ...
        {-99}, 'BoundaryString', {'boundary'}, 'Eventlist', [output_path event_type '_eventlist.txt']);
    EEG = pop_binlister(EEG, 'BDF', bin_filename, 'IndexEL',  ...
        1, 'Voutput', 'EEG');

    if strcmp(event_type, 'feedback')
        EEG = pop_epochbin(EEG, latency, [-500, 0]);
    else
        EEG = pop_epochbin(EEG, latency, 'none');
    end
    EEG = eeg_checkset(EEG);
    EEG = pop_exporteegeventlist(EEG , 'Filename',  [output_path  event_type '_eventlist.txt']);