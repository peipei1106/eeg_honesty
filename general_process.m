clear;

output_path_root = './output/preprocessed';
rawdata_path = './rawdata/';

cond_names = {'low', 'mid', 'high'};    % 低、中、高条件
folder_names = {'d', 'z', 'g'};         % 对应的文件夹名称
% 三种条件下具体的金钱数额
point_levels = {{'0.01', '0.02', '0.03'}, {'0.1', '0.2', '0.3'}, {'1', '2', '3'}};
% 事件类型：预测正反面、出现结果、进行决策、做出反应、呈现金钱反馈
event_types = {'prediction', 'outcome', 'decision', 'response', 'feedback'};

cdt_files = dir(fullfile(rawdata_path, '**/*.cdt'));
n_subj = length(cdt_files);

%% preprocess data.
for sub = 1:n_subj
    %% configure
    sub_id = sprintf('s%03d', sub);
    raw_file = cdt_files(sub);
    [~, sub_name, ~] = fileparts(raw_file.name);
    input_path = [rawdata_path folder_names{cond}];
    output_path = fullfile(output_path_root, sub_name);
    if ~exist(output_path, 'dir')
        mkdir(output_path);
    end
    %% preprocessing
    setname = [sub_id '_prep'];
    if isfile([output_path, filesep, setname '.set'])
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
        
    %% extract ERP epochs without baseline correction
    % extract ERP epochs for each event type, without baseline correction
    for e = 1:length(event_types)
        ERP = erp_extract(EEG, sub_id, event_types{e});
        % save EEG sets
        setname = [sub_name '_' event_types{e} '_raw'];
        ERP.setname = setname;
        pop_saveset(ERP, 'filename', setname, 'filepath', output_path);
    
        %% calculate baseline manually
        % need a trials x channels matrix for each subject, averaged over time points in baseline window
        baseline_window = [-500, 0]; % in milliseconds
        % baseline fixation
        baseline_data = extract_baseline(ERP, baseline_window);

        %% calculate ERP with baseline correction
        ERP = erp_baseline_correction(ERP, baseline_data);
        
        %% artifact reject
        ERP = artifact_reject(ERP);
        ERP = pop_summary_AR_erp_detection(ERP, sprintf('%s/%s_%s_as.txt', output_path, sub_name, event_types{e}));
        sub_info{sub, 10} = length(find(ERP.reject.rejmanual))/ERP.trials;

        %% save final preprocessed data
        setname = [sub_name '_' event_types{e} '_clean'];
        ERP.setname = setname;
        pop_saveset(ERP, 'filename', setname, 'filepath', output_path);
        bin_counts = zeros(1, length(ERP.EVENTLIST.bdf)); 
        for i = 1:length(ERP.EVENTLIST.bdf)
            sub_info{sub, i+2} = sum([ERP.EVENTLIST.eventinfo.bini] == i);
        end
    end
end