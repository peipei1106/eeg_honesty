%% Plot GERP figures: 基于缓存数据生成ERP图（适配新金额分类）
% 新分类规则：低=0.01/0.1/1元 | 中=0.02/0.2/2元 | 高=0.03/0.3/3元

clear; clc; close all;

%% 配置参数
threshold = 0.5;
output_path_root = './output/';   % 缓存数据目录
result_path_root = './result/';   % 图片输出目录
channels = {'Fz', 'FCz', 'Cz', 'CPz', 'Pz', 'Oz', 'POz'};  % 要绘制的通道
toi = [-200 1000];  % 时间窗口（ms）

% 创建结果目录
if ~exist(result_path_root, 'dir')
    mkdir(result_path_root);
end

%% 绘图规格定义（核心：新分类的bin合并逻辑）
figure_specs = {
    % -------------------------- Prediction 事件 --------------------------
    'prediction', [1 2 3 4 5 6 7 8 9], ones(1,9)/9, 1, 'GERP_prediction.png', {'全条件'};
    'prediction', [1 4 7], ones(1,3)/3, 1, 'GERP_prediction_低金额.png', {'低金额(0.01/0.1/1元)'};
    'prediction', [2 5 8], ones(1,3)/3, 1, 'GERP_prediction_中金额.png', {'中金额(0.02/0.2/2元)'};
    'prediction', [3 6 9], ones(1,3)/3, 1, 'GERP_prediction_高金额.png', {'高金额(0.03/0.3/3元)'};
    
    % -------------------------- Outcome 事件 --------------------------
    'outcome', [1:12], ones(1,12)/12, 1, 'GERP_outcome.png', {'全条件'};
    'outcome', [1 4 7 10], ones(1,4)/4, 1, 'GERP_outcome_低金额.png', {'低金额(0.01/0.1/1元)'};
    'outcome', [2 5 8 11], ones(1,4)/4, 1, 'GERP_outcome_中金额.png', {'中金额(0.02/0.2/2元)'};
    'outcome', [3 6 9 12], ones(1,4)/4, 1, 'GERP_outcome_高金额.png', {'高金额(0.03/0.3/3元)'};
    'outcome', [1 7; 4 10], [ones(1,2)/2; ones(1,2)/2], [1 2], 'GERP_outcome_低金额_结果.png', {'低金额正确','低金额错误'};
    
    % -------------------------- Decision 事件 --------------------------
    'decision', [1:6], ones(1,6)/6, 1, 'GERP_decision.png', {'全条件'};
    'decision', [1 4], ones(1,2)/2, 1, 'GERP_decision_低金额.png', {'低金额(0.01/0.1/1元)'};
    'decision', [2 5], ones(1,2)/2, 1, 'GERP_decision_中金额.png', {'中金额(0.02/0.2/2元)'};
    'decision', [3 6], ones(1,2)/2, 1, 'GERP_decision_高金额.png', {'高金额(0.03/0.3/3元)'};
    
    % -------------------------- Response 事件 --------------------------
    'response', [1:6], ones(1,6)/6, 1, 'GERP_response.png', {'全条件'};
    'response', [1 4], ones(1,2)/2, 1, 'GERP_response_低金额.png', {'低金额(0.01/0.1/1元)'};
    'response', [2 5], ones(1,2)/2, 1, 'GERP_response_中金额.png', {'中金额(0.02/0.2/2元)'};
    'response', [3 6], ones(1,2)/2, 1, 'GERP_response_高金额.png', {'高金额(0.03/0.3/3元)'};
    
    % -------------------------- Feedback 事件 --------------------------
    'feedback', [1:6], ones(1,6)/6, 1, 'GERP_feedback.png', {'全条件'};
    'feedback', [1 4], ones(1,2)/2, 1, 'GERP_feedback_低金额.png', {'低金额(0.01/0.1/1元)'};
    'feedback', [2 5], ones(1,2)/2, 1, 'GERP_feedback_中金额.png', {'中金额(0.02/0.2/2元)'};
    'feedback', [3 6], ones(1,2)/2, 1, 'GERP_feedback_高金额.png', {'高金额(0.03/0.3/3元)'};
    
    % -------------------------- Ending 事件 --------------------------
    'ending', [1:6], ones(1,6)/6, 1, 'GERP_ending.png', {'全条件'};
    'ending', [1 4], ones(1,2)/2, 1, 'GERP_ending_低金额.png', {'低金额(0.01/0.1/1元)'};
    'ending', [2 5], ones(1,2)/2, 1, 'GERP_ending_中金额.png', {'中金额(0.02/0.2/2元)'};
    'ending', [3 6], ones(1,2)/2, 1, 'GERP_ending_高金额.png', {'高金额(0.03/0.3/3元)'};
};

fprintf('开始绘制ERP图（适配新金额分类）...\n');
fprintf('新分类规则：低=0.01/0.1/1元 | 中=0.02/0.2/2元 | 高=0.03/0.3/3元\n\n');

%% 主绘图循环
loaded_event = '';
GERP_base = [];
data_cache = [];

for spec_idx = 1:size(figure_specs, 1)
    % 提取当前绘图规格
    event = figure_specs{spec_idx, 1};
    bin_indices = figure_specs{spec_idx, 2};
    weights = figure_specs{spec_idx, 3};
    plot_bins = figure_specs{spec_idx, 4};
    figure_name = figure_specs{spec_idx, 5};
    bin_labels = figure_specs{spec_idx, 6};

    % 加载基础ERP数据（每个事件仅加载一次）
    if ~strcmp(event, loaded_event)
        grand_erp_file = sprintf('%sGERP_%s.erp', output_path_root, event);
        if ~exist(grand_erp_file, 'file')
            warning('基础ERP文件不存在：%s，跳过该图', grand_erp_file);
            continue;
        end
        GERP_base = pop_loaderp('filename', grand_erp_file);
        loaded_event = event;
        data_cache = [];
    end

    % 合并bin（按新分类规则）
    if ~isempty(bin_indices)
        GERP = apply_bin_composition(GERP_base, bin_indices, weights, bin_labels);
        
        % 加载缓存数据，计算SEM
        mat_file = sprintf('%s%s_data.mat', output_path_root, event);
        if ~exist(mat_file, 'file')
            error('缓存数据不存在：%s，请先运行preprocess_gerp_data_new.m', mat_file);
        end
        if isempty(data_cache)
            S = load(mat_file, 'data');
            data_cache = S.data;
        end
        sem_comp = compute_composed_sem(data_cache, bin_indices, weights);
        GERP.binerror = sem_comp;
        
        % 确定要绘制的bin数
        [~, ~, n_comp] = normalize_comp_shape(bin_indices, weights);
        plot_bins = 1:n_comp;
    else
        GERP = GERP_base;
    end

    % 绘制并保存图片
    try
        plot_GERP_figure(GERP, event, channels, plot_bins, toi, figure_name);
        fprintf('✓ 已保存：%s\n', figure_name);
    catch ME
        warning('绘制%s失败：%s', figure_name, ME.message);
    end
end

fprintf('\n绘图完成！所有图片保存在 %s 目录下\n', result_path_root);

%% 子函数1：合并bin
function GERP_comp = apply_bin_composition(GERP, bin_indices, weights, bin_labels)
    [idx_mat, w_mat, n_comp] = normalize_comp_shape(bin_indices, weights);
    formulas = cell(n_comp, 1);

    % 生成bin合并公式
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

%% 子函数2：计算合并bin的SEM
function sem_comp = compute_composed_sem(data, bin_indices, weights)
    [N, ~, T, C] = size(data);
    [idx_mat, w_mat, n_comp] = normalize_comp_shape(bin_indices, weights);

    subj_comp = nan(N, n_comp, T, C);
    for m = 1:n_comp
        X = data(:, idx_mat(m, :), :, :);  % 被试×合并bin×时间×通道
        W = reshape(w_mat(m, :), 1, [], 1, 1);  % 权重矩阵
        subj_comp(:, m, :, :) = sum(X .* W, 2);  % 加权求和
    end

    % 计算SEM（标准误）
    sem = std(subj_comp, 0, 1) ./ sqrt(N);
    sem_comp = squeeze(permute(sem, [4, 3, 2, 1]));  % 通道×时间×bin
    if n_comp == 1
        sem_comp = reshape(sem_comp, C, T, 1);
    end
end

%% 子函数3：标准化合并矩阵形状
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

%% 子函数4：绘制ERP图
function plot_GERP_figure(GERP, event, channels, bin_list, toi, figure_name)
    result_path_root = './result/';
    
    % 映射通道名到索引
    chan_indices = nan(1, numel(channels));
    for ch = 1:numel(channels)
        idx = find(strcmpi({GERP.chanlocs.labels}, channels{ch}));
        chan_indices(ch) = ~isempty(idx) ? idx : ch;
    end
    n_chan = numel(chan_indices);
    box_size = [ceil(n_chan/3), 3];

    % 绘制ERP图
    pop_ploterps(GERP, bin_list, chan_indices, ...
            'Axsize', [0.05 0.08], 'BinNum', 'off', ...
            'Blc', [num2str(min(toi)) ' 0'], 'Box', box_size, ...
            'ChLabel', 'on', 'SEM', 'on', ...
            'FontSizeChan', 10, 'FontSizeLeg', 12, 'FontSizeTicks', 10, ...
            'LegPos', 'bottom', 'LineWidth', 2, ...
            'Maximize', 'on', 'Style', 'Classic', ...
            'xscale', [toi(1) toi(2) toi(1):100:toi(2)]);
    
    % 添加标题（标注新分类）
    title(sprintf('Grand Average ERP for %s (新金额分类)', event), 'FontSize', 14);
    
    % 保存图片
    saveas(gcf, fullfile(result_path_root, figure_name));
    close(gcf);
end