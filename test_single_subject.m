% Test script for processing a single subject
% 用于测试单个被试的处理流程

clear;

% ========== Configuration ==========
output_path_root = './output/preprocessed';
rawdata_path = './rawdata/';

cond_names = {'low', 'mid', 'high'};    % 低、中、高条件
folder_names = {'d', 'z', 'g'};         % 对应的文件夹名称
point_levels = {{'0.01', '0.02', '0.03'}, {'0.1', '0.2', '0.3'}, {'1', '2', '3'}};
event_types = {'Prediction', 'HeadTail', 'PredictionCorrect', 'FJ', 'GainLost'};

% ========== Select a single subject for testing ==========
sub_test = 1;  % 修改这个数字来测试不同的被试 (1, 2, 3, ...)

cnt_files = dir(fullfile(rawdata_path, '**/*.cnt'));
n_subj = length(cnt_files);

fprintf('Total subjects found: %d\n', n_subj);
fprintf('Testing subject: %d\n', sub_test);

if sub_test > n_subj
    error('Subject index exceeds available subjects!');
end

% ========== Process single subject ==========
sub = sub_test;

%% configure
sub_id = sprintf('s%03d', sub);
raw_file = cnt_files(sub);
[~, sub_name, ~] = fileparts(raw_file.name);
output_path = fullfile(output_path_root, sub_name);

fprintf('\nProcessing subject: %s\n', sub_name);
fprintf('Output path: %s\n', output_path);

if ~exist(output_path, 'dir')
    mkdir(output_path);
end

%% preprocessing
setname = [sub_id '_prep'];
if isfile([output_path, filesep, setname '.set'])
    fprintf('Loading existing preprocessed data...\n');
    EEG = pop_loadset(setname, output_path);
else
    fprintf('Starting preprocessing...\n');
    ALLEEG = cell(3,1);
    for cond = 1:3
        fprintf('  Loading condition %d (%s)...\n', cond, cond_names{cond});
        input_path = [rawdata_path folder_names{cond}];
        ALLEEG{cond} = pop_loadcnt(fullfile(input_path, raw_file.name), 'dataformat', 'Curry Binary', 'memmapfile', '');
    end
    
    % Merge all conditions
    fprintf('  Merging conditions...\n');
    EEG = pop_mergeset(ALLEEG, [1,2,3]);
    clear ALLEEG;
    
    fprintf('  Re-referencing to M1 M2...\n');
    EEG = pop_reref(EEG, [33 43]);
    
    fprintf('  Removing channels (HEO, VEO, TRIGGER, CB1, CB2)...\n');
    EEG = pop_select(EEG, 'rmchannel',{'HEO','VEO','TRIGGER', 'CB1', 'CB2'});
    
    fprintf('  Resampling to 500 Hz...\n');
    EEG = pop_resample(EEG, 500);
    
    fprintf('  Applying bandpass filter (0.05-30 Hz)...\n');
    EEG = pop_basicfilter(EEG, 1:60, 'Boundary', 'boundary', 'Cutoff', [0.05 30], ...
            'Design', 'butter', 'Filter', 'bandpass', 'Order',  2, 'RemoveDC', 'on' );
    
    fprintf('  Applying notch filter at 50 Hz...\n');
    EEG = pop_basicfilter(EEG, 1:60, 'Boundary', 'boundary', 'Cutoff', 50, ...
            'Design', 'notch', 'Filter', 'PMnotch', 'Order', 180, 'RemoveDC', 'on' );
    
    EEG = eeg_checkset(EEG);
    
    fprintf('  Running ICA...\n');
    EEG = eeg_ica(EEG);
    
    setname = [sub_id '_prep'];
    EEG.setname = setname;
    pop_saveset(EEG, 'filename', setname, 'filepath', output_path);
    fprintf('Preprocessing completed. Data saved.\n\n');
end

%% remove artifact components according to ICLable
fprintf('Removing artifact components...\n');
art = find(EEG.reject.gcompreject)';
fprintf('  Found %d artifact components\n', length(art));
EEG = pop_subcomp(EEG, art, 0, 0);
EEG = eeg_checkset(EEG);

setname = [sub_name '_clean'];
EEG.setname = setname;
pop_saveset(EEG, 'filename', setname, 'filepath', output_path);

%% extract ERP epochs without baseline correction
fprintf('\nExtracting ERP epochs...\n');
for e = 1:length(event_types)
    fprintf('  Processing event type: %s\n', event_types{e});
    EEG = extract_erp(EEG, sub_id, event_types{e});
    
    % save EEG sets
    setname = [sub_name '_' event_types{e} '_raw'];
    EEG.setname = setname;
    pop_saveset(EEG, 'filename', setname, 'filepath', output_path);

    %% calculate baseline manually
    % Only extract baseline once
    if e == 1
        baseline_window = [-500, 0]; % in milliseconds
        fprintf('    Extracting baseline (window: %d to %d ms)...\n', baseline_window(1), baseline_window(2));
        baseline_data = extract_baseline(EEG, baseline_window);
    end

    %% calculate ERP with baseline correction
    fprintf('    Applying baseline correction...\n');
    EEG = erp_baseline_correction(EEG, baseline_data);
    
    %% artifact reject
    fprintf('    Performing artifact rejection...\n');
    EEG = artifact_reject(EEG);
    EEG = pop_summary_AR_eeg_detection(EEG, sprintf('%s/%s_as.txt', output_path, event_types{e}));
    reject_rate = length(find(EEG.reject.rejmanual))/EEG.trials;
    fprintf('      Rejection rate: %.2f%%\n', reject_rate * 100);

    %% save final preprocessed data
    setname = [sub_name '_' event_types{e} '_clean'];
    EEG.setname = setname;
    pop_saveset(EEG, 'filename', setname, 'filepath', output_path);

    %% compute ERP and save as .erp file
    fprintf('    Computing ERP...\n');
    ERP = compute_erp(EEG, sub_id, event_types{e});
    erpname = ERP.erpname;
    pop_savemyerp(ERP, 'filename', strcat(erpname, '.erp'), 'filepath', output_path);
end

fprintf('\nProcessing completed for subject %s!\n', sub_name);
fprintf('Output saved to: %s\n', output_path);
