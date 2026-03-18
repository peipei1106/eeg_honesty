clear; clc; close all;
%% Configuration
<<<<<<< Updated upstream
output_path_root = './output/';
result_path_root = './result/';
event_types = {'prediction', 'outcome', 'decision', 'response', 'feedback', 'ending'};
threshold = 0.5; % threshold for bad trial percentage tolerance
channels = {'Fz', 'FCz', 'Cz', 'CPz', 'Pz', 'Oz', 'POz'}; % specify channels of interest, e.g., {'Fz', 'Cz', 'Pz'}
n_chan = length(channels);
box_size = [ceil(n_chan/3), 3];
toi = [-200 800]; % specify time of interest in ms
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

%% Plot GERP with SEM shading for each event type
for e = 1:length(event_types)
    event = event_types{e};
    grand_erp_filename = sprintf([output_path_root, 'GERP_%s_%d.erp'], event, threshold*100);
    if exist(grand_erp_filename, 'file')
        GERP = pop_loaderp('filename', grand_erp_filename);
        % Find corresponding channel indices based on ERP.chanlocs
        chan_indices = nan(1, numel(channels));
        for ch = 1:numel(channels)
            chan_name = channels{ch};
            idx = find(strcmpi({GERP.chanlocs.labels}, chan_name));
            if ~isempty(idx)
                chan_indices(ch) = idx;
            else
                error('Channel %s not found in ERP data.', chan_name);
            end
        end

        % If want to merge channels...
        % GERP = pop_erpchanoperator(GERP, {'nch1 = (ch19+ch42+ch24)/3 label Avg_FzCzPz'});
<<<<<<< Updated upstream
        GERP = pop_ploterps(GERP, 1:numel(GERP.bindescr), chan_indices, ...
                'Axsize', [0.05 0.08], 'BinNum', 'off', ...
                'Blc', [num2str(min(toi)) ' 0'], 'Box', box_size, ...
                'ChLabel', 'on', 'SEM', 'on', ...
                'FontSizeChan',  10, 'FontSizeLeg',  12, 'FontSizeTicks',  10, ...
                'LegPos', 'bottom', 'LineWidth', 2, ... 
                'Maximize', 'on', 'Style', 'Classic', ...
                'Tag', 'ERP_figure', 'Transparency', 0.8, ...
                'xscale', [toi(1) toi(2) toi(1):100:toi(2)]);
        title(sprintf('Grand Average ERP for %s', event),"FontSize", 14);
        fprintf('GERP saved to: %s\n', fullfile(result_path_root, sprintf('GERP_%s_%d.png', event, threshold*100)));
        saveas(gcf, fullfile(result_path_root, sprintf('GERP_%s_%d.png', event, threshold*100)));
        close(gcf);
=======
        pop_ploterps(GERP, 1:numel(GERP.bindescr), chan_indices, ...
                'AutoYlim', 'off', 'Axsize', [0.05 0.08], 'BinNum', 'off', ...
                'Blc', [num2str(min(toi)) ' 0'], 'Box', box_size, 'ChLabel', 'on', 'SEM', 'on', ...
                'FontSizeChan',  10, 'FontSizeLeg',  12, 'FontSizeTicks',  10, ...
                'LegPos', 'bottom', 'LineWidth', 2, 'yscale', -3:1:3, ...
                'Maximize', 'off', 'Style', 'Classic', ...
                'Tag', 'ERP_figure', 'Transparency', 0.8, 'xscale', min(toi):100:max(toi));
        title(sprintf('Grand Average ERP for %s at %s', event, channels{ch}));
>>>>>>> Stashed changes
    else
        fprintf('Grand average ERP file not found for event type: %s\n', event);
    end
end

%% Get ERP values for statistical analysis
latency = [280 320];
polarity = 'positive';
% This parameter need to be modified according to the actual number of bins of the event type
bin_indices = 1:numel(GERP.bindescr);
pop_geterpvalues(erp_file_list_name, latency, bin_indices, chan_indices, ...
            'Baseline', [num2str(min(toi)) ' 0'], 'FileFormat', 'erpset', 'Fracreplace', 'NaN', ...
            'Peakpolarity', polarity, 'Measure', 'peakampbl', 'Warning', 'on', ...
            'Binlabel', 'on', 'SendtoWorkspace', 'on');

% TO-DO
% There seemly be a MEASUREMENT variable after running pop_geterpvalues
% Extract all subjects' ERP peak values for each event type
% Run RM-ANOVA on these values