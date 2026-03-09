clear;

output_path_root = './output';
rawdata_path = './rawdata/';

cond_names = {'low', 'mid', 'high'};    % 低、中、高条件
folder_names = {'d', 'z', 'g'};         % 对应的文件夹名称
% 三种条件下具体的金钱数额
point_levels = {{'0.01', '0.02', '0.03'}, {'0.1', '0.2', '0.3'}, {'1', '2', '3'}};
% 事件类型：预测正反面、出现结果、进行决策、做出反应、呈现金钱反馈
event_types = {'Prediction', 'HeadTail', 'PredictionCorrect', 'FJ', 'GainLost'};

%% Find all complete subjects (with all 3 conditions)
fprintf('Scanning for complete subjects...\n');
complete_subjects = {};

% 扫描第一个条件文件夹获取所有被试ID
cond_path = fullfile(rawdata_path, folder_names{1});
cnt_files_cond1 = dir(fullfile(cond_path, '*.cnt'));

for i = 1:length(cnt_files_cond1)
    file_name = cnt_files_cond1(i).name;
    % 提取被试ID (文件格式: sub_id-{cond}.cnt)
    parts = strsplit(file_name, '-');
    sub_id = parts{1};
    
    % 检查是否在所有三个条件中都存在
    all_exist = true;
    for cond = 1:3
        cond_path_check = fullfile(rawdata_path, folder_names{cond});
        expected_file = fullfile(cond_path_check, [sub_id '-' folder_names{cond} '.cnt']);
        if ~isfile(expected_file)
            all_exist = false;
            break;
        end
    end
    
    if all_exist
        complete_subjects{end+1} = sub_id;
    end
end

n_subj = length(complete_subjects);
fprintf('Found %d complete subjects\n', n_subj);

if n_subj == 0
    error('No complete subjects found!');
end

sub_info = cell(n_subj, 2 + length(event_types)); % 存储每个被试的基本信息和每种事件类型的trial数量

%% preprocess data
for sub = 1:n_subj
    %% configure
    sub_id = complete_subjects{sub};
    output_path_sub = fullfile(output_path_root, sub_id);
    output_path = fullfile(output_path_sub, filesep, 'preprocessed');
    check_path(output_path);
    %% preprocessing
    setname = [sub_id '_prep.set'];
    if isfile([output_path, filesep, setname])
        EEG = pop_loadset(setname, output_path);
    else
        for cond = 1:3
            cond_path = fullfile(rawdata_path, folder_names{cond});
            file_name = [sub_id '-' folder_names{cond} '.cnt'];
            file_path = fullfile(cond_path, file_name);
            ALLEEG(cond) = pop_loadcnt(file_path, 'memmapfile', '');
        end
        % Merge all conditions, though they were not recored at the same time
        EEG = pop_mergeset(ALLEEG, [1,2,3]);
        clear ALLEEG;
        EEG = pop_reref(EEG, [33 43]); % M1 M2; check
        EEG = pop_select(EEG, 'rmchannel',{'HEO','VEO','TRIGGER', 'CB1', 'CB2'});
        EEG = pop_resample(EEG, 500);
        EEG = pop_basicfilter(EEG, 1:60, 'Boundary', 'boundary', 'Cutoff', [0.05 30], ...
                'Design', 'butter', 'Filter', 'bandpass', 'Order',  2, 'RemoveDC', 'on' );
        EEG  = pop_basicfilter(EEG, 1:60, 'Boundary', 'boundary', 'Cutoff', 50, ...
                'Design', 'notch', 'Filter', 'PMnotch', 'Order', 180, 'RemoveDC', 'on' );
        EEG=pop_chanedit(EEG, {'lookup','./external/standard_1020.elc'});
        EEG = eeg_checkset(EEG);
        % WARN: we are applying ICA on the merged dataset
        % Better to visual inspect for the first few subjects
        EEG = eeg_ica(EEG);
        setname = [sub_id '_prep'];
        EEG.setname = setname;
        pop_saveset(EEG, 'filename', setname, 'filepath', output_path);
    end
    %% remove artifact components according to ICLable
    art = find(EEG.reject.gcompreject)';
    EEG = pop_subcomp(EEG, art, 0, 0);
    EEG = eeg_checkset(EEG);
    setname = [sub_id '_ica'];
    EEG.setname = setname;
    pop_saveset(EEG, 'filename', setname, 'filepath', output_path);
        
    %% extract ERP epochs without baseline correction
    % extract ERP epochs for each event type, without baseline correction
    for e = 1:length(event_types)
        EEG = extract_erp(EEG, sub_id, event_types{e});
        % save EEG sets
        setname = [sub_id '_' event_types{e} '_raw'];
        EEG.setname = setname;
        pop_saveset(EEG, 'filename', setname, 'filepath', output_path);
    
        %% calculate baseline manually
        % Only extract baseline once
        % Baseline should cover the last 500ms of the fixation period
        if e == 1
            % need a trials x channels matrix for each subject, averaged over time points in baseline window
            baseline_window = [-500, 0]; % in milliseconds
            % baseline fixation
            baseline_data = extract_baseline(EEG, baseline_window);
        end

        %% calculate ERP with baseline correction
        % All event types share the same baseline
        EEG = erp_baseline_correction(EEG, baseline_data);
        
        %% artifact reject
        EEG = artifact_reject(EEG);
        EEG = pop_summary_AR_eeg_detection(EEG, sprintf('%s/%s_as.txt', output_path, event_types{e}));
        sub_info{sub, 10} = length(find(EEG.reject.rejmanual))/EEG.trials;

        %% save final preprocessed data
        setname = [sub_id '_' event_types{e} '_clean'];
        EEG.setname = setname;
        pop_saveset(EEG, 'filename', setname, 'filepath', output_path);
        bin_counts = zeros(1, length(EEG.EVENTLIST.bdf)); 
        for i = 1:length(EEG.EVENTLIST.bdf)
            sub_info{sub, i+2} = sum([EEG.EVENTLIST.eventinfo.bini] == i);
        end

        %% compute ERP and save as .erp file
        output_path = [output_path_sub, '/erp'];
        check_path(output_path);
        ERP = compute_erp(EEG, sub_id, event_types{e});
        erpname = ERP.erpname;
        pop_savemyerp(ERP, 'filename', strcat(erpname, '.erp'), 'filepath', output_path);
    end
end