%% WORKFLOW OVERVIEW
% ___________________________________________________________________________________
%
% This script generates ERP figures using PRE-CACHED subject-level bindata.
%
% WORKFLOW:
%   1. preprocess_gerp_data.m    → Extract subjects' bindata once, save .mat cache
%                                  (5-10 min, done once)
%   2. plot_gerp.m (THIS SCRIPT) → Load cache, compose bins, compute SEM, plot figures
%                                  (~20 sec, rerunnable for any composition change)
%
% KEY INNOVATION:
%   Instead of re-reading 156 subjects × 6 events = 936 ERP files for each plot,
%   all bindata is cached. Any bin composition afterwards is just matrix operations.
%   SEM is computed CORRECTLY including covariance terms (not naive formula).
%
% CUSTOMIZING FIGURES:
%   Edit the figure_specs table below (line ~70) to add/remove/modify any figure.
%   See comments in that section for detailed usage examples.
%
% ___________________________________________________________________________________

%% Plotting configuration - using cached subject-level bindata for correct SEM
% Prerequisite: run preprocess_gerp_data.m first to generate .mat cache files
threshold = 0.5;
output_path_root = './output/';
result_path_root = './result/';
channels = {'Fz', 'FCz', 'Cz', 'CPz', 'Pz', 'Oz', 'POz'};
toi = [-200 1000];

if ~exist(result_path_root, 'dir')
    mkdir(result_path_root);
end

%% Figure specifications for all plots
% Table-driven configuration for generating ERP plots.
% Each row defines ONE figure: {event, bin_indices, weights, plot_bins, figure_name, bin_labels}
%
% COLUMN DESCRIPTIONS:
% ___________________________________________________________________________________
% 1. event: 'prediction' | 'outcome' | 'decision' | 'response' | 'feedback' | 'ending'
%
% 2. bin_indices: Which original bins to combine
%      - EMPTY [] = No composition, use all original bins as-is
%      - Vector [b1 b2 ...] = Single composition from these bins (avg)
%      - Matrix [b1 b2 ...; b3 b4 ...] = Multiple compositions (each row = one new bin)
%
% 3. weights: Linear combination weights (must match bin_indices shape)
%      - Single composition: ones(1,K)/K for simple average, or custom weights
%      - Multiple comp: M x K matrix, where M = number of composed bins
%
% 4. plot_bins: Which composed bins to show in final figure
%      - Scalar: show single bin (e.g., 1)
%      - Vector: show multiple (e.g., [1 2] or 1:3)
%      - Auto-calculated if multi-row weights (not needed to set manually)
%
% 5. figure_name: Filename for saved PNG (saved to ./result/)
%
% 6. bin_labels: Labels used by pop_binoperator for composed bins
%      - {} for no composition
%      - {'全条件'} for single composed bin
%      - {'正确','错误'} for two composed bins
%
% USAGE EXAMPLES:
% ___________________________________________________________________________________
% EXAMPLE 1: No composition (use original bins)
%   'outcome', [], [], 1:12, 'GERP_outcome_all_bins.png'
%   → Loads original 12 bins from GERP, plots all of them
%
% EXAMPLE 2: Single composition (simple average)
%   'outcome', [1 2 3 4 5 6 7 8 9 10 11 12], ones(1,12)/12, 1, 'GERP_outcome_avg.png'
%   → Combines bins 1-12 by averaging (weight = 1/12 each), shows 1 result bin
%
% EXAMPLE 3: Single composition (unequal weights, e.g., correct vs error)
%   'outcome', [1 2 3 7 8 9; 4 5 6 10 11 12], [ones(1,6)/6; ones(1,6)/6], [1 2], 'GERP_outcome_correct_vs_error.png'
%   → Creates 2 new bins:
%       - Composed Bin 1: (b1+b2+b3+b7+b8+b9)/6 = correct responses
%       - Composed Bin 2: (b4+b5+b6+b10+b11+b12)/6 = error responses
%     Shows both in one figure
%
% EXAMPLE 4: Multiple compositions (one row per new bin)
%   'outcome', [1 7; 2 8; 3 9; 4 10; 5 11; 6 12], ones(6,2)/2, [1 2 3 4 5 6], 'GERP_outcome_6bins.png'
%   → Creates 6 new bins, each from 2 original bins (average):
%       - Composed Bin 1: (b1+b7)/2 = low amount correct
%       - Composed Bin 2: (b2+b8)/2 = medium amount correct
%       - ... etc for all 6
%     Shows all 6 in one figure
%
% HOW TO ADD A NEW FIGURE:
% ___________________________________________________________________________________
% 1. Identify the EVENT and what COMPOSITION you want
% 2. Write bin_indices (MATLAB indexing, 1-based)
% 3. Define weights to match (should sum to 1.0 per composition for equal weight)
% 4. Set plot_bins (indices of composed bins to display)
% 5. Choose a descriptive figure_name
% 6. Add a new row to the table below
%
% EXAMPLE: Single comparison figure with 2 composed bins for 'feedback' event
%   To show (b1+b2)/2 vs (b3+b4)/2:
%   'feedback', [1 2; 3 4], [ones(1,2)/2; ones(1,2)/2], [1 2], 'GERP_feedback_custom.png';
%
% ___________________________________________________________________________________

figure_specs = {
    % Prediction: 9 bins 
    'prediction', [1 2 3 4 5 6 7 8 9], ones(1,9)/9, 1, 'GERP_prediction.png', {'全条件'};
    'prediction', [], [], 1:3, 'GERP_prediction_低金额.png', {};
    'prediction', [], [], 4:6, 'GERP_prediction_中金额.png', {};
    'prediction', [], [], 7:9, 'GERP_prediction_高金额.png', {};
    
    % Outcome: 12 bins
    'outcome', [1 2 3 4 5 6 7 8 9 10 11 12], ones(1,12)/12, 1, 'GERP_outcome.png', {'全条件'};
    'outcome', [1 2 3 4 5 6; 7 8 9 10 11 12], [ones(1,6)/6; ones(1,6)/6], [1 2], 'GERP_outcome_结果.png', {'正面','反面'};
    'outcome', [1 2 3; 4 5 6; 7 8 9; 10 11 12], [ones(1,3)/3; ones(1,3)/3; ones(1,3)/3; ones(1,3)/3], [1 2 3 4], 'GERP_outcome_结果_按键.png', {'正面正确','正面错误','反面正确','反面错误'};
    'outcome', [1 7; 2 8; 3 9; 4 10; 5 11; 6 12], ones(6,2)/2, [1 2 3 4 5 6], 'GERP_outcome_金额_结果.png', {'低金额正确','中金额正确','高金额正确','低金额错误','中金额错误','高金额错误'};
    'outcome', [1 4 7 10; 2 5 8 11; 3 6 9 12], ones(3,4)/4, [1 2 3], 'GERP_outcome_金额.png', {'低金额','中金额','高金额'};
    'outcome', [1,7; 4,10], [ones(1,2)/2; ones(1,2)/2], [1, 2], 'GERP_outcome_低金额.png', {'低金额正确','低金额错误'};
    'outcome', [2,8; 5,11], [ones(1,2)/2; ones(1,2)/2], [1, 2], 'GERP_outcome_中金额.png', {'中金额正确','中金额错误'};
    'outcome', [3,9; 6,12], [ones(1,2)/2; ones(1,2)/2], [1, 2], 'GERP_outcome_高金额.png', {'高金额正确','高金额错误'};
    'outcome', [1 2 3 7 8 9; 4 5 6 10 11 12], [ones(1,6)/6; ones(1,6)/6], [1 2], 'GERP_outcome_按键.png', {'正确','错误'};
    
    % Decision: 6 bins
    'decision', [1 2 3 4 5 6], ones(1,6)/6, 1, 'GERP_decision.png', {'全条件'};
    'decision', [1 2 3; 4 5 6], [ones(1,3)/3; ones(1,3)/3], [1 2], 'GERP_decision_按键.png', {'正确','错误'};
    'decision', [1 4; 2 5; 3 6], ones(3,2)/2, [1 2 3], 'GERP_decision_金额.png', {'低金额','中金额','高金额'};
    'decision', [], [], [1,4], 'GERP_decision_低金额.png', {};
    'decision', [], [], [2,5], 'GERP_decision_中金额.png', {};
    'decision', [], [], [3,6], 'GERP_decision_高金额.png', {};
    'decision', [], [], 1:6, 'GERP_decision_金额_按键.png', {};
    
    % Response: 6 bins
    'response', [1 2 3 4 5 6], ones(1,6)/6, 1, 'GERP_response.png', {'全条件'};
    'response', [1 2 3; 4 5 6], [ones(1,3)/3; ones(1,3)/3], [1 2], 'GERP_response_按键.png', {'正确','错误'};
    'response', [1 4; 2 5; 3 6], ones(3,2)/2, [1 2 3], 'GERP_response_金额.png', {'低金额','中金额','高金额'};
    'response', [], [], [1,4], 'GERP_response_低金额.png', {};
    'response', [], [], [2,5], 'GERP_response_中金额.png', {};
    'response', [], [], [3,6], 'GERP_response_高金额.png', {};
    'response', [], [], 1:6, 'GERP_response_金额_按键.png', {};
    
    % Feedback: 6 bins
    'feedback', [1 2 3 4 5 6], ones(1,6)/6, 1, 'GERP_feedback.png', {'全条件'};
    'feedback', [1 2 3; 4 5 6], [ones(1,3)/3; ones(1,3)/3], [1 2], 'GERP_feedback_反馈.png', {'收益','损失'};
    'feedback', [1 4; 2 5; 3 6], ones(3,2)/2, [1 2 3], 'GERP_feedback_金额.png', {'低金额','中金额','高金额'};
    'feedback', [], [], [1,4], 'GERP_feedback_低金额.png', {};
    'feedback', [], [], [2,5], 'GERP_feedback_中金额.png', {};
    'feedback', [], [], [3,6], 'GERP_feedback_高金额.png', {};
    'feedback', [], [], 1:6, 'GERP_feedback_金额_反馈.png', {};
    
    % Ending: 6 bins
    'ending', [1 2 3 4 5 6], ones(1,6)/6, 1, 'GERP_ending.png', {'全条件'};
    'ending', [1 2 3; 4 5 6], [ones(1,3)/3; ones(1,3)/3], [1 2], 'GERP_ending_反馈.png', {'收益','损失'};
    'ending', [1 4; 2 5; 3 6], ones(3,2)/2, [1 2 3], 'GERP_ending_金额.png', {'低金额','中金额','高金额'};
    'ending', [], [], [1,4], 'GERP_ending_低金额.png', {};
    'ending', [], [], [2,5], 'GERP_ending_中金额.png', {};
    'ending', [], [], [3,6], 'GERP_ending_高金额.png', {};
    'ending', [], [], 1:6, 'GERP_ending_金额_反馈.png', {};
};

fprintf('Processing %d figure specifications...\n', size(figure_specs,1));

%% Main loop: process each figure specification
loaded_event = '';
GERP_base = [];
data_cache = [];

for spec_idx = 1:size(figure_specs, 1)
    % DEBUGGING TIP: If a specific figure fails, uncomment below to debug:
    % if spec_idx >= 5 && spec_idx <= 7  % Only process figures 5-7
    % if ~strcmp(figure_specs{spec_idx, 1}, 'outcome')  % Skip non-outcome figs
    %     continue;
    % end
    
    event = figure_specs{spec_idx, 1};
    bin_indices = figure_specs{spec_idx, 2};
    weights = figure_specs{spec_idx, 3};
    plot_bins = figure_specs{spec_idx, 4};
    figure_name = figure_specs{spec_idx, 5};
    bin_labels = figure_specs{spec_idx, 6};

    % Load base GERP once per event
    if ~strcmp(event, loaded_event)
        grand_erp_filename = sprintf([output_path_root, 'GERP_%s.erp'], event);
        if ~exist(grand_erp_filename, 'file')
            warning('Grand ERP file not found: %s. Skipping figure...', grand_erp_filename);
            continue;
        end
        GERP_base = pop_loaderp('filename', grand_erp_filename);
        loaded_event = event;
        data_cache = [];
    end
    
    if ~isempty(bin_indices)
        % Compose bins on original GERP to preserve valid ERPLAB structure
        GERP = apply_bin_composition(GERP_base, bin_indices, weights, bin_labels);

        % Load cached subject data once per event for offline SEM replacement
        mat_filename = sprintf('%s%s_data.mat', output_path_root, event);
        if ~exist(mat_filename, 'file')
            error('Cached data not found: %s. Run preprocess_gerp_data.m first.', mat_filename);
        end
        if isempty(data_cache)
            S = load(mat_filename, 'data');
            data_cache = S.data;
        end
        % DEBUGGING: Inspect what's being composed
        % fprintf('  Spec %d: %s composition from bins %s, %d composed outputs\n', ...
        %     spec_idx, event, mat2str(bin_indices), size(weights,1));

        % Replace SEM with offline-computed SEM for composed bins
        sem_comp = compute_composed_sem(data_cache, bin_indices, weights);
        GERP.binerror = sem_comp;
        
        % Determine number of composed bins
        [~, ~, n_comp] = normalize_comp_shape(bin_indices, weights);
        if n_comp > 1
            plot_bins = 1:n_comp;
        else
            plot_bins = 1;
        end
    else
        % No composition: use original GERP and its original SEM
        GERP = GERP_base;
    end
    
    % Plot and save
    try
        plot_GERP_figure(GERP, event, channels, plot_bins, toi, figure_name);
        fprintf('✓ Saved: %s\n', figure_name);
    catch ME
        warning('Failed to plot %s: %s', figure_name, ME.message);
    end
end

fprintf('\nPlotting complete!\n');

%% Helper functions

function GERP_comp = apply_bin_composition(GERP, bin_indices, weights, bin_labels)
    [idx_mat, w_mat, n_comp] = normalize_comp_shape(bin_indices, weights);
    formulas = cell(n_comp, 1);

    if isempty(bin_labels)
        bin_labels = arrayfun(@(m) sprintf('comp_%d', m), 1:n_comp, 'UniformOutput', false);
    end

    for m = 1:n_comp
        terms = cell(1, size(idx_mat, 2));
        for k = 1:size(idx_mat, 2)
            terms{k} = sprintf('%.12g*b%d', w_mat(m, k), idx_mat(m, k));
        end
        formulas{m} = sprintf('nb%d = (%s) label %s', m, strjoin(terms, '+'), bin_labels{m});
    end

    GERP_comp = pop_binoperator(GERP, formulas);
end

function sem_comp = compute_composed_sem(data, bin_indices, weights)
    [N, ~, T, C] = size(data);
    [idx_mat, w_mat, n_comp] = normalize_comp_shape(bin_indices, weights);

    subj_comp = nan(N, n_comp, T, C);
    for m = 1:n_comp
        X = data(:, idx_mat(m, :), :, :); % N x K x T x C
        W = reshape(w_mat(m, :), 1, [], 1, 1);
        subj_comp(:, m, :, :) = sum(X .* W, 2);
    end

    sem = std(subj_comp, 0, 1) ./ sqrt(N); % 1 x n_comp x T x C
    sem_comp = squeeze(permute(sem, [4, 3, 2, 1])); % C x T x n_comp

    if n_comp == 1
        sem_comp = reshape(sem_comp, C, T, 1);
    end
end

function [idx_mat, w_mat, n_comp] = normalize_comp_shape(bin_indices, weights)
    if isvector(bin_indices)
        idx_mat = bin_indices(:)';
    else
        idx_mat = bin_indices;
    end

    if isvector(weights)
        w_mat = weights(:)';
    else
        w_mat = weights;
    end

    n_comp = size(idx_mat, 1);
end

function plot_GERP_figure(GERP, event, channels, bin_list, toi, figure_name)
    % Plot ERP figure using pop_ploterps
    result_path_root = './result/';
    
    % Map requested channel names to indices
    chan_indices = nan(1, numel(channels));
    for ch = 1:numel(channels)
        chan_name = channels{ch};
        idx = find(strcmpi({GERP.chanlocs.labels}, chan_name));
        if ~isempty(idx)
            chan_indices(ch) = idx;
        else
            warning('Channel %s not found in GERP. Using all channels.', chan_name);
            chan_indices(ch) = ch;
        end
    end
    
    n_chan = numel(chan_indices);
    box_size = [ceil(n_chan/3), 3];
    
    pop_ploterps(GERP, bin_list, chan_indices, ...
            'Axsize', [0.05 0.08], 'BinNum', 'off', ...
            'Blc', [num2str(min(toi)) ' 0'], 'Box', box_size, ...
            'ChLabel', 'on', 'SEM', 'on', ...
            'FontSizeChan',  10, 'FontSizeLeg',  12, 'FontSizeTicks',  10, ...
            'LegPos', 'bottom', 'LineWidth', 2, ...
            'Maximize', 'on', 'Style', 'Classic', ...
            'Tag', sprintf('ERP_figure_%s', event), 'Transparency', 0.8, ...
            'xscale', [toi(1) toi(2) toi(1):100:toi(2)]);
    
    title(sprintf('Grand Average ERP for %s', event), 'FontSize', 14);
    saveas(gcf, fullfile(result_path_root, figure_name));
    close(gcf);
end
