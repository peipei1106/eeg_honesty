% Test script for processing a single subject
% 用于测试单个被试的处理流程

clear;

% ========== Configuration ==========
output_path_root = './output';
rawdata_path = './rawdata/';

cond_names = {'low', 'mid', 'high'};    % 低、中、高条件
folder_names = {'d', 'z', 'g'};         % 对应的文件夹名称
point_levels = {{'0.01', '0.02', '0.03'}, {'0.1', '0.2', '0.3'}, {'1', '2', '3'}};
event_types = {'prediction', 'outcome', 'decision', 'response', 'feedback'};

% ========== Find all complete subjects (with all 3 conditions) ==========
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

% ========== Select a single subject for testing ==========
sub_test = 1;  % 修改这个数字来测试不同的被试 (1, 2, 3, ...)

fprintf('Testing subject: %d\n', sub_test);

if sub_test > n_subj
    error('Subject index exceeds available subjects!');
end

% ========== Process single subject ==========
sub_id = complete_subjects{sub_test};
output_path_sub = fullfile(output_path_root, sub_id);

fprintf('\nProcessing subject: %s\n', sub_id);
fprintf('Subject output path: %s\n', output_path_sub);

check_path(output_path_sub);

%% preprocessing
setname = [sub_id '_prep.set'];

if isfile([output_path_sub, filesep, setname])
    fprintf('Loading existing preprocessed data...\n');
    EEG = pop_loadset(setname, output_path_sub);
else
    fprintf('Starting preprocessing...\n');
    for cond = 1:3
        fprintf('  Loading condition %d (%s)...\n', cond, cond_names{cond});
        cond_path = fullfile(rawdata_path, folder_names{cond});
        file_name = [sub_id '-' folder_names{cond} '.cnt'];
        file_path = fullfile(cond_path, file_name);
        fprintf('    File: %s\n', file_path);
        ALLEEG(cond) = pop_loadcnt(file_path, 'memmapfile', '');
    end
    
    % Merge all conditions
    fprintf('  Merging conditions...\n');
    EEG = pop_mergeset(ALLEEG, [1,2,3]);
    clear ALLEEG;
    
    fprintf('  Removing channels (TRIGGER, CB1, CB2)...\n');
    EEG = pop_select(EEG, 'rmchannel',{'TRIGGER', 'CB1', 'CB2'});
    
    fprintf('  Resampling to 1000 Hz...\n');
    EEG = pop_resample(EEG, 1000);
    
    fprintf('  Applying bandpass filter (0.05-30 Hz)...\n');
    EEG = pop_basicfilter(EEG, 1:62, 'Boundary', 'boundary', 'Cutoff', [0.05 30], ...
            'Design', 'butter', 'Filter', 'bandpass', 'Order',  2, 'RemoveDC', 'on' );
    
    fprintf('  Applying notch filter at 50 Hz...\n');
    EEG = pop_basicfilter(EEG, 1:62, 'Boundary', 'boundary', 'Cutoff', 50, ...
            'Design', 'notch', 'Filter', 'PMnotch', 'Order', 180, 'RemoveDC', 'on' );
    EEG=pop_chanedit(EEG, {'lookup','./external/standard_1020.elc'});

    fprintf('  Identifying bad channels...\n');
    original_chanlocs = EEG.chanlocs;
    EEG = clean_rawdata(EEG, ...
        'FlatlineCriterion',5, ...        % remove channels flat >5 s
        'ChannelCriterion',0.8, ...       % min correlation with neighbors
        'LineNoiseCriterion',4, ...       % excessive line noise
        'Highpass','off', ...
        'BurstCriterion','off', ...
        'WindowCriterion','off');

    fprintf('  Interpolating bad channels...\n');
    EEG = pop_interp(EEG, original_chanlocs, 'spherical');

    fprintf('  Re-referencing to M1 M2...\n');
    EEG = pop_reref(EEG, {'M1', 'M2'});
    EEG = eeg_checkset(EEG);
    
    fprintf('  Running ICA...\n');
    EEG = eeg_ica(EEG);
    
    setname = [sub_id '_prep'];
    EEG.setname = setname;
    pop_saveset(EEG, 'filename', setname, 'filepath', output_path_sub);
    fprintf('Preprocessing completed. Data saved.\n\n');
end

%% remove artifact components according to ICLable
fprintf('Removing artifact components...\n');
art = find(EEG.reject.gcompreject)';
fprintf('  Found %d artifact components\n', length(art));
EEG = pop_subcomp(EEG, art, 0, 0);
EEG = eeg_checkset(EEG);

setname = [sub_id '_ica'];
EEG.setname = setname;
pop_saveset(EEG, 'filename', setname, 'filepath', output_path_sub);

%% extract ERP epochs without baseline correction
fprintf('\nExtracting ERP epochs...\n');
for e = 1:length(event_types)
    fprintf('  Processing event type: %s\n', event_types{e});
    latency = [-500, 1000]; % in milliseconds
    EEG = extract_erp(EEG, sub_id, event_types{e}, latency);
    
    % save EEG sets
    setname = [sub_id '_' event_types{e} '_raw'];
    EEG.setname = setname;
    pop_saveset(EEG, 'filename', setname, 'filepath', output_path_sub);

    %% calculate baseline manually
    % Only extract baseline once
    if e == 1
        baseline_window = [-500, 0]; % in milliseconds
        fprintf('    Extracting baseline (window: %d to %d ms)...\n', baseline_window(1), baseline_window(2));
        baseline_data = extract_baseline(EEG, baseline_window);
    end

    %% calculate ERP with baseline correction
    if e ~= 5
        fprintf('    Applying baseline correction...\n');
        EEG = erp_baseline_correction(EEG, baseline_data);
    end
    %% artifact reject
    fprintf('    Performing artifact rejection...\n');
    EEG = artifact_reject(EEG);
    EEG = pop_summary_AR_eeg_detection(EEG, sprintf('%s/%s_as.txt', output_path_sub, event_types{e}));
    reject_rate = length(find(EEG.reject.rejmanual))/EEG.trials;
    fprintf('      Rejection rate: %.2f%%\n', reject_rate * 100);

    %% save final preprocessed data
    setname = [sub_id '_' event_types{e} '_clean'];
    EEG.setname = setname;
    pop_saveset(EEG, 'filename', setname, 'filepath', output_path_sub);

    %% compute ERP and save as .erp file
    fprintf('    Computing ERP...\n');
    ERP = compute_erp(EEG, event_types{e});
    erpname = ERP.erpname;
    pop_savemyerp(ERP, 'filename', strcat(erpname, '.erp'), 'filepath', output_path_sub);
end

fprintf('\nProcessing completed for subject %s!\n', sub_id);
fprintf('Output saved to: %s\n', output_path_sub);
