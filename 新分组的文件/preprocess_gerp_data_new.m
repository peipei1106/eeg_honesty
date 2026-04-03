%% Preprocess GERP data: extract subject-level bindata and cache as .mat files
% This script reads all subjects' ERP data once and stores them as .mat matrices
% Format: data(N, B, T, C) where N=subjects, B=bins, T=timepoints, C=channels
% Subsequent plot_gerp.m will compute SEM from these cached matrices offline

clear; clc; close all;

%% Configuration
% PREREQUISITES:
%   1. Run compute_gerp.m first (generates ./output/GERP_*.erp and *_erp_list files)
%   2. Ensure ./output/ directory exists with subject subdirectories

output_path_root = './output/';
result_path_root = './result/'; % 确保结果保存路径存在
if ~exist(result_path_root, 'dir'), mkdir(result_path_root); end

threshold = 0.5;
event_types = {'prediction', 'outcome', 'decision', 'response', 'feedback', 'ending'};

% 预期 Bin 数量 (对应新分类逻辑)
% prediction: 9 (0.01, 0.02, 0.03, 0.1, 0.2, 0.3, 1, 2, 3)
% outcome: 12 (正面/反面 x 正确/错误 x 低/中/高位阶)
% 其他: 6 (正确/错误 或 收益/损失 x 低/中/高位阶)
expected_bins = struct(...
    'prediction', 3, ...
    'outcome', 12, ...
    'decision', 6, ...
    'response', 6, ...
    'feedback', 6, ...
    'ending', 6);

fprintf('开始预处理 ERP 数据并生成缓存文件...\n');
fprintf('目标格式: (被试数 N × Bin数 B × 时间点 T × 通道数 C)\n\n');

%% Process each event type
for e = 1:length(event_types)
    event = event_types{e};
    
    % 查找 ERP 列表文件
    % 尝试匹配不同的命名格式，确保能找到文件
    erp_file_list_name = fullfile(output_path_root, [event '_erp_list.txt']);
    if ~exist(erp_file_list_name, 'file')
        % 如果找不到，尝试带 threshold 的命名格式
        erp_file_list_name = sprintf([output_path_root, '%s_erp_list_%d.txt'], event, threshold*100);
    end
    
    if ~exist(erp_file_list_name, 'file')
        warning('未找到事件 %s 的 ERP 列表文件 (%s)，跳过...', event, erp_file_list_name);
        continue;
    end
    
    % 读取被试路径
    subject_erp_paths = readlines(erp_file_list_name);
    subject_erp_paths = subject_erp_paths(subject_erp_paths ~= "");
    N = numel(subject_erp_paths);
    
    if N == 0
        warning('事件 %s 的列表为空，跳过...', event);
        continue;
    end
    
    fprintf('\n[%d/%d] 正在处理事件: %s (%d 个被试)', e, length(event_types), event, N);
    
    % 加载第一个被试以确定维度
    try
        ERP_first = pop_loaderp('filename', char(subject_erp_paths(1)));
        [C, T, B] = size(ERP_first.bindata);
    catch
        warning('无法加载被试数据: %s', subject_erp_paths(1));
        continue;
    end
    
    % 验证 Bin 数量是否符合预期
    if B ~= expected_bins.(event)
        fprintf('\n  注意: 事件 %s 预期 %d 个 Bin，实际发现 %d 个。将按实际数量缓存。', ...
            event, expected_bins.(event), B);
    end
    
    % 预分配矩阵 (N x B x T x C)
    data = nan(N, B, T, C);
    
    % 循环提取所有被试的 bindata
    fprintf('\n  进度: ');
    for i = 1:N
        try
            ERP = pop_loaderp('filename', char(subject_erp_paths(i)));
            % ERP.bindata 原始维度是 [通道 C x 时间 T x Bin B]
            % 转置为 [Bin B x 时间 T x 通道 C] 并放入大矩阵
            data(i, :, :, :) = permute(ERP.bindata, [3, 2, 1]);
        catch
            fprintf('\n  错误: 无法读取第 %d 个被试 (%s)', i, subject_erp_paths(i));
        end
        
        if mod(i, 20) == 0 || i == N
            fprintf('%d..', i);
        end
    end
    
    % 保存为 .mat 文件
    % 同时保存在 output 和 result 文件夹以备 plot_gerp 调用
    mat_filename = fullfile(output_path_root, [event '_data.mat']);
    save(mat_filename, 'data', '-v7.3');
    
    % 复制一份到 result 文件夹作为双保险
    save(fullfile(result_path_root, [event '_data.mat']), 'data', '-v7.3');
    
    fprintf('\n  完成! 缓存保存至: %s\n', mat_filename);
    
    clear data ERP ERP_first;
end

fprintf('\n所有事件预处理完毕！现在可以运行 plot_gerp.m 生成图表了。\n');