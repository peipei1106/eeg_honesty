%% 清理工作空间
clear; clc;

%% 预定义路径
output_path_root = 'I:/output/';  % 输出路径，修改为 I 盘下的路径
result_path_root = 'I:/result/';  % 结果保存路径，修改为 I 盘下的路径

% 创建保存结果的文件夹（如果没有的话）
if ~exist(result_path_root, 'dir')
    mkdir(result_path_root);
end

%% 生成图的配置
figure_specs = {
    % Outcome: 正确条件图
    'outcome', [1 7; 2 8; 3 9], ones(3,2)/2, [1 2 3], 'plot_outcome_conditions_正确.png', {'1元正确', '2元正确', '3元正确'};
    
    % Outcome: 错误条件图
    'outcome', [4 10; 5 11; 6 12], ones(3,2)/2, [1 2 3], 'plot_outcome_conditions_错误.png', {'1元错误', '2元错误', '3元错误'};
};

% 输出图形结果
fprintf('Processing %d figure specifications...\n', size(figure_specs, 1));

%% 主循环：按配置生成每一张图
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

    % 加载事件的 GERP 数据（只需加载一次）
    if ~strcmp(event, loaded_event)
        grand_erp_filename = sprintf([output_path_root, 'GERP_%s.erp'], event);
        if ~exist(grand_erp_filename, 'file')
            warning('Grand ERP 文件未找到：%s。跳过该图...', grand_erp_filename);
            continue;
        end
        GERP_base = pop_loaderp('filename', grand_erp_filename);
        loaded_event = event;
        data_cache = [];
    end
    
    if ~isempty(bin_indices)
        % 根据 bin 索引生成新的 bin 组合
        GERP = apply_bin_composition(GERP_base, bin_indices, weights, bin_labels);

        % 加载缓存的数据（只有第一次需要）
        mat_filename = sprintf('%s%s_data.mat', output_path_root, event);
        if ~exist(mat_filename, 'file')
            error('缓存数据未找到：%s。请先运行 preprocess_gerp_data.m 进行预处理。', mat_filename);
        end
        if isempty(data_cache)
            S = load(mat_filename, 'data');
            data_cache = S.data;
        end

        % 计算新的标准误差 (SEM)
        sem_comp = compute_composed_sem(data_cache, bin_indices, weights);
        GERP.binerror = sem_comp;
        
        % 计算已组合的 bin 数量
        [~, ~, n_comp] = normalize_comp_shape(bin_indices, weights);
        if n_comp > 1
            plot_bins = 1:n_comp;
        else
            plot_bins = 1;
        end
    else
        % 没有组合 bin，则直接使用原始 GERP 和标准误差
        GERP = GERP_base;
    end
    
    % 绘制并保存结果
    try
        plot_GERP_figure(GERP, event, {'Fz', 'FCz', 'Cz', 'CPz', 'Pz', 'Oz', 'POz'}, plot_bins, [-200 1000], figure_name);
        fprintf('✓ 已保存：%s\n', figure_name);
    catch ME
        warning('绘制 %s 失败：%s', figure_name, ME.message);
    end
end

fprintf('\n绘制完成！\n');

%% 帮助函数

% 生成并应用新的 bin 组合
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

% 计算 SEM（标准误差）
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

% 获取并绘制 GERP 图
function plot_GERP_figure(GERP, event, channels, bin_list, toi, figure_name)
    % 绘制 ERP 图使用 pop_ploterps
    result_path_root = 'I:/result/';  % 确保路径设置为 I 盘

    % 找到相应电极的索引
    chan_indices = nan(1, numel(channels));
    for ch = 1:numel(channels)
        chan_name = channels{ch};
        idx = find(strcmpi({GERP.chanlocs.labels}, chan_name));
        if ~isempty(idx)
            chan_indices(ch) = idx;
        else
            warning('电极 %s 未找到，使用所有电极。', chan_name);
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

% 正常化 bin 和权重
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