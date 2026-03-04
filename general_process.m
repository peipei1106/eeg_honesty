clear;

output_path = './output/preprocessed';
rawdata_path = './rawdata';

cond_names = {'low', 'mid', 'high'};
folder_names = {'d', 'z', 'g'};
point_levels = {{'0.01', '0.02', '0.03'}, {'0.1', '0.2', '0.3'}, {'1', '2', '3'}};

cdt_files = dir(fullfile(rawdata_path, '**/*.cdt'));
n_subj = length(cdt_files);

%% preprocess data.
for sub = 1:n_subj
    %% configure
    sub_id = sprintf('s%03d', sub);
    raw_file = cdt_files(sub);
    [~, sub_name, ~] = fileparts(raw_file.name);
    input_path = [rawdata_path '/' folder_names{cond}];
    %% preprocessing
    setname = [sub_id '_prep'];
    if isfile([output_path, setname '.set'])
        EEG = pop_loadset(setname, output_path);
    else
        ALLEEG = cell(3,1);
        for cond = 1:3
            ALLEEG{cond} = pop_loadcnt(fullfile(input_path, raw_file.name), 'dataformat', 'Curry Binary', 'memmapfile', '');
        end
        EEG = pop_mergeset(ALLEEG, [1,2,3]);
        clear ALLEEG;
        EEG = pop_reref(EEG, [33 43]); % M1 M2; check
        EEG = pop_select(EEG, 'rmchannel',{'HEO','VEO','TRIGGER', 'CB1', 'CB2'});
        EEG = pop_resample(EEG, 500);
        EEG = pop_basicfilter(EEG, 1:60, 'Boundary', 'boundary', 'Cutoff', [0.05 30], ...
                'Design', 'butter', 'Filter', 'bandpass', 'Order',  2, 'RemoveDC', 'on' );
        EEG  = pop_basicfilter(EEG, 1:60, 'Boundary', 'boundary', 'Cutoff', 50, ...
                'Design', 'notch', 'Filter', 'PMnotch', 'Order', 180, 'RemoveDC', 'on' );
        EEG = eeg_checkset(EEG);
        EEG = eeg_ica(EEG);
        setname = [sub_id '_prep'];
        EEG.setname = setname;
        pop_saveset(EEG, 'filename', setname, 'filepath', output_path);
    end
    %% artifact reject
    art = find(EEG.reject.gcompreject)';
    EEG = pop_subcomp(EEG, art, 0, 0);
    EEG = eeg_checkset(EEG);
    setname = [sub_name '_clean'];
    EEG.setname = setname;
    pop_saveset(EEG, 'filename', setname, 'filepath', output_path);
        
    %% summary artifact rejection
    EEG = erp_extract(EEG, output_path);
    
    
    %% save EEG sets
    setname = [sub_name '_complete'];
    EEG.setname = setname;
    pop_saveset(EEG, 'filename', setname, 'filepath', output_path);

    %% calculate baseline manually
    % need a trial x channel matrix for each subject, averaged over time points in baseline window
    baseline_window = [-500, 0]; % in milliseconds
    % baseline fixation
    baseline_data = extract_baseline(EEG, baseline_window);

    %% calculate ERP with baseline correction
    event_type = {'prediction', 'outcome', 'decision', 'response', 'feedback'};
    ERP_set = extract_erp(EEG, baseline_data);
    
    EEG = artifact_reject(EEG);
    EEG = pop_summary_AR_eeg_detection(EEG, sprintf('%s/%s_artifact summary.txt', output_path, sub_name));
    sub_info{sub, 10} = length(find(EEG.reject.rejmanual))/EEG.trials;
    setname = [sub_name '_epoch'];
    EEG.setname = setname;
    pop_saveset(EEG, 'filename', setname, 'filepath', output_path);
    bin_counts = zeros(1, length(EEG.EVENTLIST.bdf)); 
    for i = 1:length(EEG.EVENTLIST.bdf)
        sub_info{sub, i+2} = sum([EEG.EVENTLIST.eventinfo.bini] == i);
    end
end