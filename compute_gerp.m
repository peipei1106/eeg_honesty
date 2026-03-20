clear; clc; close all;
%% Configuration
output_path_root = './output/';
result_path_root = './result/';
event_types = {'prediction', 'outcome', 'decision', 'response', 'feedback', 'ending'};
threshold = 0.5; % threshold for bad trial percentage tolerance

%% Identify bad subjects based on artifact rejection results

subject_info = readtable([output_path_root, filesep, 'subject_info.csv']);
% Table structure: subject_id | bad_channels_interpolated | {event}_total_epochs | {event}_artifact_trials

% Calculate the percentage of bad trials for each subject, averaged across all event types
subject_info.bad_trial_percentage = mean(subject_info{:, contains(subject_info.Properties.VariableNames, '_artifact_trials')}, 2) ./ mean(subject_info{:, contains(subject_info.Properties.VariableNames, '_total_epochs')}, 2);

% Get the list of good subjects based on the threshold
good_subjects = subject_info.subject_id(subject_info.bad_trial_percentage < threshold);

% Get the list of good subject directories
good_subject_dirs = arrayfun(@(id) fullfile(output_path_root, id{1}), good_subjects, 'UniformOutput', false);

%% Save the list of good subjects directories to a text file for each event type
for e = 1:length(event_types)
    % Filename: {output_path_root}/{sub_id}/{sub_id}_{event}.erp
    event = event_types{e};
    erp_file_list_name = sprintf([output_path_root, '%s_erp_list_%2d.txt'], event, threshold*100);
    fid = fopen(erp_file_list_name, 'w');
    for i = 1:length(good_subject_dirs)
        sub_dir = good_subject_dirs{i};
        sub_id = good_subjects{i};
        erp_file_path = fullfile(sub_dir, sprintf('%s_%s.erp', sub_id, event));
        if exist(erp_file_path, 'file')
            fprintf(fid, '%s\n', erp_file_path);
        else
            fprintf('ERP file not found for subject %s, event %s: %s\n', sub_id, event, erp_file_path);
        end
    end
    fclose(fid);
end

%% Compute grand average ERP for each event type
fprintf('\nComputing grand average ERP for each event type...\n');
for e = 1:length(event_types)
    event = event_types{e};
    erp_file_list_name = sprintf([output_path_root, '%s_erp_list_%2d.txt'], event, threshold*100);
    if exist(erp_file_list_name, 'file')
        GERP = pop_gaverager(erp_file_list_name, 'SEM', 'on', 'Weighted', 'on');
        GERP.erpname = ['GERP_' event];
        grand_erp_filename =  [GERP.erpname '.erp'];
        pop_savemyerp(GERP, 'filename', grand_erp_filename, 'filepath', output_path_root);
        fprintf('Grand average ERP for %s saved to: %s\n', event, grand_erp_filename);
    else
        fprintf('No ERP files found for event type: %s\n', event);
    end
end



plot_gerp;