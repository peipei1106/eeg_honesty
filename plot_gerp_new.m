%% WORKFLOW OVERVIEW
% ___________________________________________________________________________________
%
% This script generates ERP figures using PRE-CACHED subject-level bindata.
%
% WORKFLOW:
%   1. preprocess_gerp_data.m    → Extract subjects' bindata once, save .mat cache
%   2. plot_gerp.m (THIS SCRIPT) → Load cache, compose bins, compute SEM, plot figures
%
% NEW CLASSIFICATION LOGIC (Magnitude-based):
%   Low-Mag:  0.01, 0.1, 1.0  (Bins 1, 4, 7 in original prediction)
%   Mid-Mag:  0.02, 0.2, 2.0  (Bins 2, 5, 8 in original prediction)
%   High-Mag: 0.03, 0.3, 3.0  (Bins 3, 6, 9 in original prediction)
% ___________________________________________________________________________________

%% Plotting configuration
threshold = 0.5;
output_path_root = './output/';
result_path_root = './result/';
channels = {'Fz', 'FCz', 'Cz', 'CPz', 'Pz', 'Oz', 'POz'};
toi = [-200 1000];

if ~exist(result_path_root, 'dir')
    mkdir(result_path_root);
end

%% Figure specifications - 兼容 3-Bin 逻辑并保持原图表清单一致
figure_specs = {
    % === Prediction (原 9 Bins 逻辑已重映射为 3 Bins) ===
    % Bin1:低位阶(0.01/0.1/1), Bin2:中位阶, Bin3:高位阶
    'prediction', [1 2 3], ones(1,3)/3, 1, 'GERP_prediction.png', {'全条件总平均'};
    'prediction', 1, 1, 1, 'GERP_prediction_低金额.png', {'低位阶(0.01/0.1/1)'};
    'prediction', 2, 1, 1, 'GERP_prediction_中金额.png', {'中位阶(0.02/0.2/2)'};
    'prediction', 3, 1, 1, 'GERP_prediction_高金额.png', {'高位阶(0.03/0.3/3)'};
    
    % === Outcome (12 Bins: 1-3正正, 4-6正误, 7-9反正, 10-12反误) ===
    'outcome', [1:12], ones(1,12)/12, 1, 'GERP_outcome.png', {'全条件'};
    'outcome', [1:6; 7:12], [ones(1,6)/6; ones(1,6)/6], [1 2], 'GERP_outcome_结果.png', {'正面','反面'};
    'outcome', [1:3; 4:6; 7:9; 10:12], [ones(1,3)/3; ones(1,3)/3; ones(1,3)/3; ones(1,3)/3], [1 2 3 4], 'GERP_outcome_结果_按键.png', {'正面正确','正面错误','反面正确','反面错误'};
    'outcome', [1 7; 2 8; 3 9; 4 10; 5 11; 6 12], ones(6,2)/2, [1 2 3 4 5 6], 'GERP_outcome_金额_结果.png', {'低位阶正确','中位阶正确','高位阶正确','低位阶错误','中位阶错误','高位阶错误'};
    'outcome', [1 4 7 10; 2 5 8 11; 3 6 9 12], [ones(1,4)/4; ones(1,4)/4; ones(1,4)/4], [1 2 3], 'GERP_outcome_金额.png', {'低位阶','中位阶','高位阶'};
    'outcome', [1 7; 4 10], [ones(1,2)/2; ones(1,2)/2], [1 2], 'GERP_outcome_低金额.png', {'低位阶正确','低位阶错误'};
    'outcome', [2 8; 5 11], [ones(1,2)/2; ones(1,2)/2], [1 2], 'GERP_outcome_中金额.png', {'中位阶正确','中位阶错误'};
    'outcome', [3 9; 6 12], [ones(1,2)/2; ones(1,2)/2], [1 2], 'GERP_outcome_高金额.png', {'高位阶正确','高位阶错误'};
    'outcome', [1 2 3 7 8 9; 4 5 6 10 11 12], [ones(1,6)/6; ones(1,6)/6], [1 2], 'GERP_outcome_按键.png', {'正确','错误'};
    
    % === Decision (6 Bins: 1-3正确, 4-6错误) ===
    'decision', [1:6], ones(1,6)/6, 1, 'GERP_decision.png', {'全条件'};
    'decision', [1 2 3; 4 5 6], [ones(1,3)/3; ones(1,3)/3], [1 2], 'GERP_decision_按键.png', {'正确','错误'};
    'decision', [1 4; 2 5; 3 6], ones(3,2)/2, [1 2 3], 'GERP_decision_金额.png', {'低位阶','中位阶','高位阶'};
    'decision', [1 4], [0.5 0.5], 1, 'GERP_decision_低金额.png', {'低位阶全条件'};
    'decision', [2 5], [0.5 0.5], 1, 'GERP_decision_中金额.png', {'中位阶全条件'};
    'decision', [3 6], [0.5 0.5], 1, 'GERP_decision_高金额.png', {'高位阶全条件'};
    'decision', [], [], 1:6, 'GERP_decision_金额_按键.png', {'L-C','M-C','H-C','L-E','M-E','H-E'};
    
    % === Response (6 Bins) ===
    'response', [1:6], ones(1,6)/6, 1, 'GERP_response.png', {'全条件'};
    'response', [1 2 3; 4 5 6], [ones(1,3)/3; ones(1,3)/3], [1 2], 'GERP_response_按键.png', {'正确','错误'};
    'response', [1 4; 2 5; 3 6], ones(3,2)/2, [1 2 3], 'GERP_response_金额.png', {'低位阶','中位阶','高位阶'};
    'response', [1 4], [0.5 0.5], 1, 'GERP_response_低金额.png', {'低位阶全条件'};
    'response', [2 5], [0.5 0.5], 1, 'GERP_response_中金额.png', {'中位阶全条件'};
    'response', [3 6], [0.5 0.5], 1, 'GERP_response_高金额.png', {'高位阶全条件'};
    'response', [], [], 1:6, 'GERP_response_金额_按键.png', {'L-C','M-C','H-C','L-E','M-E','H-E'};
    
    % === Feedback (6 Bins: 1-3收益, 4-6损失) ===
    'feedback', [1:6], ones(1,6)/6, 1, 'GERP_feedback.png', {'全条件'};
    'feedback', [1 2 3; 4 5 6], [ones(1,3)/3; ones(1,3)/3], [1 2], 'GERP_feedback_反馈.png', {'收益','损失'};
    'feedback', [1 4; 2 5; 3 6], ones(3,2)/2, [1 2 3], 'GERP_feedback_金额.png', {'低位阶','中位阶','高位阶'};
    'feedback', [1 4], [0.5 0.5], 1, 'GERP_feedback_低金额.png', {'低位阶全条件'};
    'feedback', [2 5], [0.5 0.5], 1, 'GERP_feedback_中金额.png', {'中位阶全条件'};
    'feedback', [3 6], [0.5 0.5], 1, 'GERP_feedback_高金额.png', {'高位阶全条件'};
    'feedback', [], [], 1:6, 'GERP_feedback_金额_反馈.png', {'L-G','M-G','H-G','L-L','M-L','H-L'};
    
    % === Ending (6 Bins) ===
    'ending', [1:6], ones(1,6)/6, 1, 'GERP_ending.png', {'全条件'};
    'ending', [1 2 3; 4 5 6], [ones(1,3)/3; ones(1,3)/3], [1 2], 'GERP_ending_反馈.png', {'收益','损失'};
    'ending', [1 4; 2 5; 3 6], ones(3,2)/2, [1 2 3], 'GERP_ending_金额.png', {'低位阶','中位阶','高位阶'};
    'ending', [1 4], [0.5 0.5], 1, 'GERP_ending_低金额.png', {'低位阶全条件'};
    'ending', [2 5], [0.5 0.5], 1, 'GERP_ending_中金额.png', {'中位阶全条件'};
    'ending', [3 6], [0.5 0.5], 1, 'GERP_ending_高金额.png', {'高位阶全条件'};
    'ending', [], [], 1:6, 'GERP_ending_金额_反馈.png', {'L-G','M-G','H-G','L-L','M-L','H-L'};
};
%% Main loop: process each figure specification
loaded_event = '';
GERP_base = [];
data_cache = [];

for spec_idx = 1:size(figure_specs, 1)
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
            warning('Grand ERP file not found: %s. Skipping...', grand_erp_filename);
            continue;
        end
        GERP_base = pop_loaderp('filename', grand_erp_filename);
        loaded_event = event;
        data_cache = [];
    end
    
    if ~isempty(bin_indices)
        GERP = apply_bin_composition(GERP_base, bin_indices, weights, bin_labels);
        mat_filename = sprintf('%s%s_data.mat', result_path_root, event);
        if ~exist(mat_filename, 'file')
             mat_filename = sprintf('%s%s_data.mat', output_path_root, event); % Try alternative path
        end
        
        if isempty(data_cache) && exist(mat_filename, 'file')
            S = load(mat_filename, 'data');
            data_cache = S.data;
        end
        
        if ~isempty(data_cache)
            sem_comp = compute_composed_sem(data_cache, bin_indices, weights);
            GERP.binerror = sem_comp;
        end
        
        [~, ~, n_comp] = normalize_comp_shape(bin_indices, weights);
        plot_bins = 1:n_comp;
    else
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
        X = data(:, idx_mat(m, :), :, :); 
        W = reshape(w_mat(m, :), 1, [], 1, 1);
        subj_comp(:, m, :, :) = sum(X .* W, 2);
    end
    sem = std(subj_comp, 0, 1) ./ sqrt(N); 
    sem_comp = squeeze(permute(sem, [4, 3, 2, 1])); 
    if n_comp == 1, sem_comp = reshape(sem_comp, C, T, 1); end
end

function [idx_mat, w_mat, n_comp] = normalize_comp_shape(bin_indices, weights)
    if isvector(bin_indices), idx_mat = bin_indices(:)'; else, idx_mat = bin_indices; end
    if isvector(weights), w_mat = weights(:)'; else, w_mat = weights; end
    n_comp = size(idx_mat, 1);
end

function plot_GERP_figure(GERP, event, channels, bin_list, toi, figure_name)
    result_path_root = './result/';
    chan_indices = nan(1, numel(channels));
    for ch = 1:numel(channels)
        idx = find(strcmpi({GERP.chanlocs.labels}, channels{ch}));
        if ~isempty(idx), chan_indices(ch) = idx; end
    end
    chan_indices(isnan(chan_indices)) = [];
    
    n_chan = numel(chan_indices);
    box_size = [ceil(n_chan/3), 3];
    
    pop_ploterps(GERP, bin_list, chan_indices, ...
            'Axsize', [0.05 0.08], 'BinNum', 'off', ...
            'Blc', [num2str(min(toi)) ' 0'], 'Box', box_size, ...
            'ChLabel', 'on', 'SEM', 'on', ...
            'FontSizeChan', 10, 'FontSizeLeg', 12, 'FontSizeTicks', 10, ...
            'LegPos', 'bottom', 'LineWidth', 2, ...
            'Maximize', 'on', 'Style', 'Classic', ...
            'Transparency', 0.8, ...
            'xscale', [toi(1) toi(2) toi(1):100:toi(2)]);
    
    saveas(gcf, fullfile(result_path_root, figure_name));
    close(gcf);
end