clear;

output_path_root = './output';
rawdata_path = './rawdata/';

cond_names = {'low', 'mid', 'high'};    % three conditions: low, mid, high
folder_names = {'d', 'z', 'g'};         % corresponding folder names for the three conditions
% specific point levels for each condition, used for later analysis
point_levels = {{'0.01', '0.02', '0.03'}, {'0.1', '0.2', '0.3'}, {'1', '2', '3'}};
% 事件类型：预测正反面、出现结果、进行决策、做出反应、呈现金钱反馈
event_types = {'prediction', 'outcome', 'decision', 'response', 'feedback'};

%% Find all complete subjects (with all 3 conditions)
fprintf('Scanning for complete subjects...\n');
complete_subjects = {};

% obtain all subject IDs by scanning the first condition folder
cond_path = fullfile(rawdata_path, folder_names{2});
cnt_files_cond1 = dir(fullfile(cond_path, '*.cnt'));

for i = 1:length(cnt_files_cond1)
    file_name = cnt_files_cond1(i).name;
    % Extract subject ID (format: sub_id-{cond}.cnt)
    parts = strsplit(file_name, '-');
    sub_id = parts{1};
    
    % Check if the subject exists in all three conditions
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

%% Initialize subject information structure
sub_info = struct();
sub_info.subject_id = cell(n_subj, 1);
sub_info.bad_channels_interpolated = cell(n_subj, 1);
for e = 1:length(event_types)
    sub_info.([event_types{e} '_total_epochs']) = zeros(n_subj, 1);
    sub_info.([event_types{e} '_artifact_trials']) = zeros(n_subj, 1);
end

%% preprocess data
for sub = 1:n_subj
    %% configure
    sub_id = complete_subjects{sub};
    output_path_sub = fullfile(output_path_root, sub_id);
    cond_order = [2, 1, 3]; % Assuming the order of conditions is the same for all subjects; modify if needed
    % Store subject ID
    sub_info.subject_id{sub} = sub_id;
    
    %% preprocessing
    setname = [sub_id '_prep.set'];
    if isfile([output_path_sub, filesep, setname])
        EEG = pop_loadset(setname, output_path_sub);
        % If preprocessing was loaded from file, extract bad channel info
        if isempty(sub_info.bad_channels_interpolated{sub})
            % Try to infer from saved file or set to 'unknown'
            sub_info.bad_channels_interpolated{sub} = 'unknown';
        end
    else
        for cond = 1:3
            cond_path = fullfile(rawdata_path, folder_names{cond});
            file_name = [sub_id '-' folder_names{cond} '.cnt'];
            file_path = fullfile(cond_path, file_name);
            ALLEEG(cond) = pop_loadcnt(file_path, 'memmapfile', '');
        end
        % Merge all conditions, though they were not recored at the same time
        % NOTE: Better to have the exact order of conditions for each subject
        EEG = pop_mergeset(ALLEEG, cond_order);
        clear ALLEEG;
        EEG = pop_select(EEG, 'rmchannel',{'TRIGGER', 'CB1', 'CB2'});
        EEG = pop_resample(EEG, 1000);
        EEG = pop_basicfilter(EEG, 1:62, 'Boundary', 'boundary', 'Cutoff', [0.05 30], ...
            'Design', 'butter', 'Filter', 'bandpass', 'Order',  2, 'RemoveDC', 'on' );
        EEG = pop_basicfilter(EEG, 1:62, 'Boundary', 'boundary', 'Cutoff', 50, ...
            'Design', 'notch', 'Filter', 'PMnotch', 'Order', 180, 'RemoveDC', 'on' );
        % Store original channel labels before clean up
        original_chanlocs = EEG.chanlocs;
        EEG = clean_rawdata(EEG, ...
            'FlatlineCriterion',5, ...        % remove channels flat >5 s
            'ChannelCriterion',0.8, ...       % min correlation with neighbors
            'LineNoiseCriterion',4, ...       % excessive line noise
            'Highpass','off', ...
            'BurstCriterion','off', ...
            'WindowCriterion','off');
        % Identify bad channels that were removed
        remaining_labels = {EEG.chanlocs.labels};
        original_labels = {original_chanlocs.labels};
        bad_channels = setdiff(original_labels, remaining_labels);
        % Store bad channel information for this subject
        if ~isempty(bad_channels)
            sub_info.bad_channels_interpolated{sub} = strjoin(bad_channels, ', ');
        else
            sub_info.bad_channels_interpolated{sub} = 'none';
        end
        EEG = pop_interp(EEG, original_chanlocs, 'spherical');
        EEG = pop_reref(EEG, {'M1', 'M2'});
        EEG = eeg_checkset(EEG);
        EEG = eeg_ica(EEG);
        setname = [sub_id '_prep'];
        EEG.setname = setname;
        pop_saveset(EEG, 'filename', setname, 'filepath', output_path_sub);
    end
    %% remove artifact components according to ICLable
    art = find(EEG.reject.gcompreject)';
    EEG = pop_subcomp(EEG, art, 0, 0);
    EEG = eeg_checkset(EEG);
    setname = [sub_id '_ica'];
    EEG.setname = setname;
    pop_saveset(EEG, 'filename', setname, 'filepath', output_path_sub);
        
    %% extract ERP epochs without baseline correction
    % extract ERP epochs for each event type, without baseline correction
    for e = 1:length(event_types)
        EEG = extract_erp(EEG, sub_id, event_types{e});
        % save EEG sets
        setname = [sub_id '_' event_types{e} '_raw'];
        EEG.setname = setname;
        pop_saveset(EEG, 'filename', setname, 'filepath', output_path_sub);
    
        % Record total epochs before artifact rejection
        total_epochs = EEG.trials;
        EEG = artifact_reject(EEG);
        EEG = pop_summary_AR_eeg_detection(EEG, sprintf('%s/%s_as.txt', output_path_sub, event_types{e}));
        
        %% Record epoch and artifact information
        sub_info.([event_types{e} '_total_epochs'])(sub) = total_epochs;
        % Count trials marked as artifacts
        if isfield(EEG.reject, 'rejmanual')
            artifact_count = sum(EEG.reject.rejmanual);
        elseif isfield(EEG, 'EVENTLIST') && isfield(EEG.EVENTLIST, 'trialsperbin')
            % Alternative: calculate from rejected trials in ERPLAB
            artifact_count = sum(EEG.reject.rejmanual | EEG.reject.rejthresh);
        else
            artifact_count = 0;
        end
        sub_info.([event_types{e} '_artifact_trials'])(sub) = artifact_count;
        % Baseline should cover the last 500ms of the fixation period
        if e == 1
            % need a trials x channels matrix for each subject, averaged over time points in baseline window
            baseline_window = [-500, 0]; % in milliseconds
            % baseline fixation
            baseline_data = extract_baseline(EEG, baseline_window);
        end

        %% calculate ERP with baseline correction
        % All event types share the same baseline
        if e ~= 5
            fprintf('    Applying baseline correction...\n');
            EEG = erp_baseline_correction(EEG, baseline_data);
        end
        %% artifact reject
        EEG = artifact_reject(EEG);
        EEG = pop_summary_AR_eeg_detection(EEG, sprintf('%s/%s_as.txt', output_path_sub, event_types{e}));

        %% save final preprocessed data
        setname = [sub_id '_' event_types{e} '_clean'];
        EEG.setname = setname;
        pop_saveset(EEG, 'filename', setname, 'filepath', output_path_sub);

        %% compute ERP and save as .erp file
        ERP = compute_erp(EEG, event_types{e});
        erpname = ERP.erpname;
        pop_savemyerp(ERP, 'filename', strcat(erpname, '.erp'), 'filepath', output_path_sub);
    end
end

%% Save subject information to CSV
fprintf('\nSaving subject information to CSV...\n');
% Convert structure to table for easier CSV export
T = struct2table(sub_info);
% Save to CSV file
csv_filename = fullfile(output_path_root, 'subject_info.csv');
writetable(T, csv_filename);
fprintf('Subject information saved to: %s\n', csv_filename);
