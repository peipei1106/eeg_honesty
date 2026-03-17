clear;
clc;

load('eeg_op.mat', 'eeg_op'); % load EEG processing options

output_path_root = '.\output';
rawdata_path = '.\rawdata\';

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

%% Initializing
start_sub = eeg_op.start_sub;
end_sub = eeg_op.end_sub;

% if a propotion
if start_sub < 1
    start_sub = floor(n_subj * start_sub);
end

% if a propotion
if end_sub <= 1
    end_sub = ceil(n_subj * end_sub);
end

fprintf('\n     Processing subjects from %d to %d...\n', start_sub, end_sub);
%% preprocess data
for sub = start_sub:end_sub
    %% configure
    sub_id = complete_subjects{sub};
    output_path_sub = fullfile(output_path_root, sub_id);
    check_path(output_path_sub);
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
        % EEG = pop_resample(EEG, 1000);  % No need to resample as it is already at 1000 Hz
        EEG = pop_basicfilter(EEG, 1:62, 'Boundary', '-99', 'Cutoff', [0.05 30], ...
            'Design', 'butter', 'Filter', 'bandpass', 'Order',  2, 'RemoveDC', 'on' );
        EEG = pop_basicfilter(EEG, 1:62, 'Boundary', '-99', 'Cutoff', 50, ...
            'Design', 'notch', 'Filter', 'PMnotch', 'Order', 180, 'RemoveDC', 'on' );
        % Store original channel labels before clean up
        EEG = pop_chanedit(EEG, 'lookup','./external/standard_1020.elc');
        original_chanlocs = EEG.chanlocs;
        protected_channels = {'M1', 'M2', 'HEO', 'VEO'};
        EEG_tmp = pop_select(EEG, 'rmchannel', protected_channels);
        before_chanlocs = EEG_tmp.chanlocs;
        EEG_tmp = clean_artifacts(EEG_tmp, ...
            'FlatlineCriterion',8, ...        % remove channels flat > 8 s
            'ChannelCriterion',0.7, ...       % min correlation with neighbors
            'Highpass','off', ...
            'BurstCriterion','off', ...
            'WindowCriterion','off');
        % Identify bad channels that were removed
        remaining_labels = {EEG_tmp.chanlocs.labels};
        before_labels = {before_chanlocs.labels};
        bad_channels = setdiff(before_labels, remaining_labels);
        fprintf('\n     Subject %s: Identified bad channels: %s\n', sub_id, strjoin(bad_channels, ', '));
        % Store bad channel information for this subject
        if ~isempty(bad_channels)
            sub_info.bad_channels_interpolated{sub} = strjoin(bad_channels, ', ');
        else
            sub_info.bad_channels_interpolated{sub} = 'none';
        end
        EEG = pop_select(EEG, 'rmchannel', bad_channels);
        EEG = pop_interp(EEG, original_chanlocs, 'spherical');
        EEG = pop_reref(EEG, {'M1', 'M2'});
        EEG = eeg_checkset(EEG);
        nchan = size(EEG.data, 1);
        EEG = pop_runica(EEG, 'icatype', 'runica', 'reorder', 'on', 'chanind', 1:62);
        EEG = eeg_checkset(EEG);
        setname = [sub_id '_prep'];
        EEG.setname = setname;
        pop_saveset(EEG, 'filename', setname, 'filepath', output_path_sub);
    end
    %% remove artifact components according to ICLable
    % ic_types = {'Brain' 'Muscle' 'Eye' 'Heart' 'Line Noise' 'Channel Noise' 'Other'}
    threshold = [0 0; 0.9 1; 0.8 1; 0 0; 0 0; 0.9 1; 0 0];
    EEG = iclabel(EEG);
    EEG = pop_icflag(EEG, threshold);
    art = find(EEG.reject.gcompreject)';
    EEG = pop_subcomp(EEG, art, 0, 0);
    EEG = eeg_checkset(EEG);
    setname = [sub_id '_ica'];
    EEG.setname = setname;
    % pop_saveset(EEG, 'filename', setname, 'filepath', output_path_sub);
        
    %% extract ERP epochs without baseline correction
    % extract ERP epochs for each event type, without baseline correction
    latency = [-500, 1000]; % in milliseconds
    for e = 1:length(event_types)
        event = event_types{e};

        if e >= 3
            EEG_event = edit_event(EEG, event);
            EEG_event = extract_erp(EEG_event, sub_id, event, latency);
        else
            EEG_event = extract_erp(EEG, sub_id, event, latency);
        end

        % save EEG sets
        setname = [sub_id '_' event '_raw'];
        EEG_event.setname = setname;
        % pop_saveset(EEG, 'filename', setname, 'filepath', output_path_sub);
    
        % Record total epochs before artifact rejection
        total_epochs = EEG_event.trials;
        EEG_event = artifact_reject(EEG_event);
        EEG_event = pop_summary_AR_eeg_detection(EEG_event, sprintf('%s/%s_as.txt', output_path_sub, event));

        %% Record epoch and artifact information
        sub_info.([event '_total_epochs'])(sub) = total_epochs;
        % Count trials marked as artifacts
        if isfield(EEG_event.reject, 'rejmanual')
            artifact_count = sum(EEG_event.reject.rejmanual);
        elseif isfield(EEG_event, 'EVENTLIST') && isfield(EEG_event.EVENTLIST, 'trialsperbin')
            % Alternative: calculate from rejected trials in ERPLAB
            artifact_count = sum(EEG_event.reject.rejmanual | EEG_event.reject.rejthresh);
        else
            artifact_count = 0;
        end
        sub_info.([event '_artifact_trials'])(sub) = artifact_count;
        % Baseline should cover the last 500ms of the fixation period
        if e == 1
            % need a trials x channels matrix for each subject, averaged over time points in baseline window
            baseline_window = [-500, 0]; % in milliseconds
            % baseline fixation
            baseline_data = extract_baseline(EEG_event, baseline_window);
        end

        %% calculate ERP with baseline correction
        % All event types share the same baseline
        fprintf('    Applying baseline correction...\n');
        if any(ismember(event_types{e}, {'prediction', 'feedback'}))
            EEG_event = pop_rmbase(EEG_event, baseline_window);
        else
            EEG_event = erp_baseline_correction(EEG_event, baseline_data);
        end
        %% artifact reject
        EEG_event = artifact_reject(EEG_event);
        EEG_event = pop_summary_AR_eeg_detection(EEG_event, sprintf('%s/%s_as.txt', output_path_sub, event));

        %% save final preprocessed data
        setname = [sub_id '_' event '_clean'];
        EEG_event.setname = setname;
        pop_saveset(EEG_event, 'filename', setname, 'filepath', output_path_sub);

        %% compute ERP and save as .erp file
        ERP = pop_averager(EEG_event, 'Criterion', 'good', 'DQ_custom_wins', 0, 'DQ_flag', 1, ...
    'DQ_preavg_txt', 0, 'ExcludeBoundary', 'on', 'SEM', 'on' );

        ERP.erpname = sprintf('ERP_%s', event);
        erp_filename = [sub_id '_' event '.erp'];
        ERP = pop_savemyerp(ERP, 'filename', erp_filename, 'filepath', output_path_sub);
    end

    %% Save per-subject information to this subject folder
    sub_info_sub = struct();
    sub_info_sub.subject_id = sub_info.subject_id(sub);
    sub_info_sub.bad_channels_interpolated = sub_info.bad_channels_interpolated(sub);
    for e = 1:length(event_types)
        event = event_types{e};
        sub_info_sub.([event '_total_epochs']) = sub_info.([event '_total_epochs'])(sub);
        sub_info_sub.([event '_artifact_trials']) = sub_info.([event '_artifact_trials'])(sub);
    end
    T_sub = struct2table(sub_info_sub);
    sub_csv_filename = fullfile(output_path_sub, 'subject_info.csv');
    writetable(T_sub, sub_csv_filename);
end

%% Save subject information to CSV
fprintf('\nSaving subject information to CSV...\n');
% Convert structure to table for easier CSV export
T = struct2table(sub_info);
% Save to CSV file
csv_filename = fullfile(output_path_root, 'subject_info.csv');
writetable(T, csv_filename);
fprintf('Subject information saved to: %s\n', csv_filename);

%% Save ERP file paths for each event type
fprintf('\nSaving ERP file paths lists...\n');
erp_file = save_erp_path_lists(output_path_root, event_types);
 
%% Compute grand average ERP for each event type
fprintf('\nComputing grand average ERP for each event type...\n');
for e = 1:length(event_types)
    event = event_types{e};
    erp_file_list_name = [output_path_root, filesep, event '_erp_list.txt'];
    if exist(erp_file_list_name, 'file')
        ERP = pop_gaverager(erp_file_list_name, 'SEM', 'on', 'Weighted', 'on');
        ERP.erpname = ['GERP_' event];
        grand_erp_filename =  [ERP.erpname '.erp'];
        pop_savemyerp(ERP, 'filename', grand_erp_filename, 'filepath', output_path_root);
        fprintf('Grand average ERP for %s saved to: %s\n', event, grand_erp_filename);
    else
        fprintf('No ERP files found for event type: %s\n', event);
    end
end