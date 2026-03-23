%% Preprocess GERP data: extract subject-level bindata and cache as .mat files
% This script reads all subjects' ERP data once and stores them as .mat matrices
% Format: data(N, B, T, C) where N=subjects, B=bins, T=timepoints, C=channels
% Subsequent plot_gerp.m will compute SEM from these cached matrices offline

clear; clc; close all;

%% Configuration
% PREREQUISITES:
%   1. Run compute_gerp.m first (generates ./output/GERP_*.erp and *_erp_list files)
%   2. Ensure ./output/ directory exists with subject subdirectories
%
% WHY THIS SCRIPT IS NEEDED:
%   - compose_gerp_from_data() in plot_gerp.m needs subject-level raw bindata
%   - Reading 156 subjects × 6 events = 936 ERP file loads is SLOW
%   - Solution: Extract all bindata ONCE and cache as .mat matrices
%   - Result: Any bin composition can be computed in <100ms offline
%
% OUTPUT STRUCTURE: data(N, B, T, C) for each event
%   N = 156 subjects (filtered by threshold)
%   B = orignal bins: 9(prediction) | 6 | 12 depending on event
%   T = 1501 time samples (from -200 to +1200 ms, 1 kHz sampling)
%   C = 65 channels (or fewer after interpolation)
%
% FILES CREATED:
%   ./output/prediction_data.mat  (~1.5 GB, 156×9×1501×65)
%   ./output/outcome_data.mat     (~2 GB,   156×12×1501×65)
%   ./output/decision_data.mat    (~1 GB,   156×6×1501×65)
%   ./output/response_data.mat    (~1 GB,   156×6×1501×65)
%   ./output/feedback_data.mat    (~1 GB,   156×6×1501×65)
%   ./output/ending_data.mat      (~1 GB,   156×6×1501×65)
%   TOTAL: ~6-7 GB
%
% RUNTIME: ~5-10 minutes (limited by disk I/O speed)
%
% NEXT STEP: Run plot_gerp.m to generate all figures in ~20 seconds

output_path_root = './output/';
threshold = 0.5;
event_types = {'prediction', 'outcome', 'decision', 'response', 'feedback', 'ending'};

% Expected number of bins for each event (适配edit_event新分类：按尾号分组，数量不变)
expected_bins = struct(...
    'prediction', 9, ...   % 新分类：低=1/4/7、中=2/5/8、高=3/6/9（0.01/0.1/1 | 0.02/0.2/2 | 0.03/0.3/3）
    'outcome', 12, ...     % 新分类：低=1/4/7/10、中=2/5/8/11、高=3/6/9/12
    'decision', 6, ...     % 新分类：低=1/4、中=2/5、高=3/6
    'response', 6, ...     % 新分类：低=1/4、中=2/5、高=3/6
    'feedback', 6, ...     % 新分类：低=1/4、中=2/5、高=3/6
    'ending', 6);          % 新分类：低=1/4、中=2/5、高=3/6

fprintf('Preprocessing ERP data for all event types...\n');
fprintf('This will extract subject-level bindata and cache as .mat files.\n');
fprintf('新分类规则：低=0.01/0.1/1元 | 中=0.02/0.2/2元 | 高=0.03/0.3/3元\n\n');

%% Process each event type
% LOOP: For each event type, extract all subjects' bindata and save to .mat
% Progress tracking enabled: prints every 20 subjects and final count

for e = 1:length(event_types)
    event = event_types{e};
    
    % Read subject ERP file list
    erp_file_list_name = sprintf([output_path_root, '%s_erp_list_%2d.txt'], event, threshold*100);
    if ~exist(erp_file_list_name, 'file')
        warning('ERP list file not found for event %s. Skipping...', event);
        continue;
    end
    
    subject_erp_paths = readlines(erp_file_list_name);
    subject_erp_paths = subject_erp_paths(subject_erp_paths ~= "");
    N = numel(subject_erp_paths);
    
    fprintf('\n[%d/%d] Processing event: %s (%d subjects)', e, length(event_types), event, N);
    fprintf(' → caching bindata(N×B×T×C)...');
    
    % Load first subject to get dimensions
    ERP_first = pop_loaderp('filename', char(subject_erp_paths(1)));
    [C, T, B] = size(ERP_first.bindata);
    
    % Verify expected bin count (适配新分类后的bin数量)
    if B ~= expected_bins.(event)
        warning('Event %s: 新分类后预期%d个bins，实际找到%d个。请检查edit_event.m的分组是否正确...', ...
            event, expected_bins.(event), B);
    end
    
    % Preallocate data matrix: N x B x T x C
    data = nan(N, B, T, C);
    
    % Extract bindata from all subjects
    for i = 1:N
        ERP = pop_loaderp('filename', char(subject_erp_paths(i)));
        % ERP.bindata is C x T x B, rearrange to 1 x B x T x C before assignment
        data(i, :, :, :) = permute(ERP.bindata, [3, 2, 1]);
        
        if mod(i, 20) == 0 || i == N
            fprintf('  Loaded %d/%d subjects\n', i, N);
        end
    end
    
    % Save as .mat file
    mat_filename = sprintf('%s%s_data.mat', output_path_root, event);
    save(mat_filename, 'data', '-v7.3');
    fprintf('Saved cached data to: %s (size: %.1f MB)\n\n', mat_filename, ...
        whos('-file', mat_filename, 'data').bytes / 1e6);
    
    clear data ERP ERP_first;
end

fprintf('\nPreprocessing complete. 已适配新金额分类（低=0.01/0.1/1 | 中=0.02/0.2/2 | 高=0.03/0.3/3），可运行plot_gerp.m\n');