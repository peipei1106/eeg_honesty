%% Preprocess GERP data: extract subject-level bindata and cache as .mat files
% 功能：提取所有被试的ERP数据并缓存为.mat文件，供plot_gerp快速调用
% 适配新金额分类：低=0.01/0.1/1元 | 中=0.02/0.2/2元 | 高=0.03/0.3/3元

clear; clc; close all;

%% 配置参数
output_path_root = './output/';  % ERP数据输出根目录
threshold = 0.5;                % 被试筛选阈值
event_types = {'prediction', 'outcome', 'decision', 'response', 'feedback', 'ending'};

% 各事件预期的bin数量（新分类仅改合并逻辑，数量不变）
expected_bins = struct(...
    'prediction', 9, ...   % 低=1/4/7、中=2/5/8、高=3/6/9
    'outcome', 12, ...     % 低=1/4/7/10、中=2/5/8/11、高=3/6/9/12
    'decision', 6, ...     % 低=1/4、中=2/5、高=3/6
    'response', 6, ...     % 低=1/4、中=2/5、高=3/6
    'feedback', 6, ...     % 低=1/4、中=2/5、高=3/6
    'ending', 6);          % 低=1/4、中=2/5、高=3/6

% 打印提示
fprintf('开始预处理ERP数据（适配新金额分类）...\n');
fprintf('新分类规则：低=0.01/0.1/1元 | 中=0.02/0.2/2元 | 高=0.03/0.3/3元\n\n');

%% 遍历所有事件类型，提取并缓存数据
loaded_event = '';
for e = 1:length(event_types)
    event = event_types{e};
    fprintf('[%d/%d] 处理事件：%s\n', e, length(event_types), event);

    % 读取被试ERP文件列表
    erp_list_file = sprintf('%s%s_erp_list_%2d.txt', output_path_root, event, threshold*100);
    if ~exist(erp_list_file, 'file')
        warning('ERP列表文件不存在：%s，跳过该事件', erp_list_file);
        continue;
    end
    subject_erp_paths = readlines(erp_list_file);
    subject_erp_paths = subject_erp_paths(subject_erp_paths ~= "");
    N = length(subject_erp_paths);  % 被试数量
    fprintf('  找到 %d 个有效被试\n', N);

    % 加载第一个被试的ERP数据，获取维度信息
    ERP_first = pop_loaderp('filename', char(subject_erp_paths(1)));
    [C, T, B] = size(ERP_first.bindata);  % 通道数×时间点×bin数
    if B ~= expected_bins.(event)
        warning('事件%s：预期%d个bin，实际%d个，请检查edit_event_new.m', event, expected_bins.(event), B);
    end

    % 预分配数据矩阵：被试数×bin数×时间点×通道数
    data = nan(N, B, T, C);

    % 提取所有被试的bindata
    for i = 1:N
        ERP = pop_loaderp('filename', char(subject_erp_paths(i)));
        data(i, :, :, :) = permute(ERP.bindata, [3, 2, 1]);  % 维度重排：C×T×B → B×T×C
        
        % 打印进度
        if mod(i, 20) == 0 || i == N
            fprintf('  已加载 %d/%d 被试\n', i, N);
        end
    end

    % 保存缓存文件
    mat_file = sprintf('%s%s_data.mat', output_path_root, event);
    save(mat_file, 'data', '-v7.3');
    fprintf('  缓存文件已保存：%s（大小：%.1f MB）\n\n', mat_file, whos('-file', mat_file, 'data').bytes/1e6);

    clear ERP ERP_first data;
end

fprintf('预处理完成！请运行 plot_gerp_new.m 生成ERP图\n');