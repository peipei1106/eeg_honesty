%% 计算群体ERP并画图（修复subplot报错 + 排除指定被试 + 移动硬盘路径）
% 功能：读取移动硬盘I盘ERP数据，排除指定被试后计算群体ERP并画图
% 修复点：解决subplot索引超出子图数目的报错

%% ====================== 第一步：核心配置（仅改这里即可） ======================
% 1. 移动硬盘输出路径（已改到I盘）
output_path_root = 'I:\output\';

% 2. 要排除的被试ID（s+数字格式，已去重）
exclude_subjects = {
    's6', 's9', 's14', 's16', 's17', 's21', 's27', 's34', 's38', 's47', 's49', 's52', 's53', 's54', ...
    's64', 's68', 's71', 's72', 's76', 's78', 's79', 's81', 's82', 's83', 's84', 's85', 's86', 's88', 's89', 's90', 's91', 's93', 's97', 's98', 's99', ...
    's100', 's103', 's107', 's110', 's112', 's117', 's119', 's120', 's124', 's126', 's129', 's130', 's136', 's137', 's138', 's140', 's147', 's150', 's151', 's152', 's156'
};

% 3. 实验配置（修复subplot布局）
event_types = {'prediction', 'outcome', 'decision', 'response', 'feedback'};
threshold = 0.5;          % 不良试次比例阈值
channels = {'Fz', 'Cz', 'Pz'}; % 必选：指定关注的通道（解决subplot报错）
n_chan = length(channels);
box_size = [2, 3];        % 固定2行3列，适配5个事件类型（核心修复）
toi = [-200 800];         % 感兴趣时间窗（ms）
polarity = 'negative';    % 峰值极性（negative/positive）

%% ====================== 第二步：获取有效被试列表 ======================
% 1. 读取移动硬盘里所有s开头的被试文件夹
subject_dirs = dir(fullfile(output_path_root, 's*'));
subject_dirs = subject_dirs([subject_dirs.isdir]);  % 只保留文件夹
all_subject_ids = {subject_dirs.name};              % 所有被试ID：{'s1','s2',...}

% 2. 读取被试信息表并计算不良试次比例
subject_info = readtable(fullfile(output_path_root, 'subject_info.csv'));
% 确保subject_id是sX格式（如果表里是数字，自动转换）
if isnumeric(subject_info.subject_id{1})
    subject_info.subject_id = cellstr(strcat('s', string(subject_info.subject_id)));
end

% 计算不良试次比例
subject_info.bad_trial_percentage = mean(subject_info{:, contains(subject_info.Properties.VariableNames, '_artifact_trials')}, 2) ...
    ./ mean(subject_info{:, contains(subject_info.Properties.VariableNames, '_total_epochs')}, 2);

% 过滤被试：不良试次比例 < threshold + 排除指定被试
good_subjects_by_threshold = subject_info.subject_id(subject_info.bad_trial_percentage < threshold);
final_subjects = setdiff(good_subjects_by_threshold, exclude_subjects);

% 打印确认信息
fprintf('====================== 被试筛选结果 ======================\n');
fprintf('移动硬盘总被试数：%d\n', length(all_subject_ids));
fprintf('不良试次过滤后剩余：%d\n', length(good_subjects_by_threshold));
fprintf('排除指定被试后最终参与画图：%d\n', length(final_subjects));
fprintf('==========================================================\n');

%% ====================== 第三步：提取ERP数据 + 计算群体ERP ======================
% 初始化群体ERP存储变量
group_erp_data = [];
subject_peak_values = table();  % 存储每个被试的ERP峰值
valid_subject_count = 0;        % 有效被试计数

% 遍历有效被试
for i = 1:length(final_subjects)
    sub_id = final_subjects{i};
    sub_path = fullfile(output_path_root, sub_id);
    
    % 跳过不存在的文件夹
    if ~exist(sub_path, 'dir')
        fprintf('警告：被试%s文件夹不存在，跳过\n', sub_id);
        continue;
    end
    
    % 1. 加载该被试的ERP文件
    erp_file = fullfile(sub_path, [sub_id '_erp.set']);
    if ~exist(erp_file, 'file')
        fprintf('警告：被试%s的ERP文件不存在，跳过\n', sub_id);
        continue;
    end
    
    % 2. 读取ERP数据
    [ERP, ~, ~] = pop_loadset('filename', [sub_id '_erp.set'], 'filepath', sub_path);
    
    % 3. 提取ERP峰值（沿用原逻辑）
    latency = mean(toi);  % 取时间窗中点作为潜伏期
    bin_indices = 1:numel(ERP.bindescr);  % 所有bin
    chan_indices = 1:n_chan;              % 所有指定通道
    
    % 调用ERPLAB函数提取ERP值
    pop_geterpvalues(erp_file, latency, bin_indices, chan_indices, ...
        'Baseline', [min(toi), 0], 'FileFormat', 'erpset', 'Fracreplace', 'NaN', ...
        'Peakpolarity', polarity, 'Measure', 'instabl', 'Warning', 'on', ...
        'Binlabel', 'on', 'SendtoWorkspace', 'on');
    
    % 4. 存储该被试的峰值数据
    valid_subject_count = valid_subject_count + 1;
    subject_peak_values.subject_id{valid_subject_count} = sub_id;
    subject_peak_values.peak_value{valid_subject_count} = MEASUREMENT;  % pop_geterpvalues输出的变量
    
    % 5. 累加群体ERP数据（画图用）
    if isempty(group_erp_data)
        group_erp_data = ERP.data;
    else
        group_erp_data = group_erp_data + ERP.data;
    end
end

% 计算平均群体ERP（避免除以0）
if valid_subject_count > 0
    group_erp_data = group_erp_data / valid_subject_count;
else
    error('无有效被试数据！请检查被试筛选条件或ERP文件路径');
end

%% ====================== 第四步：绘制群体ERP图（修复subplot报错） ======================
% 1. 创建画图文件夹（如果不存在）
fig_save_path = fullfile(output_path_root, 'group_erp_figures');
if ~exist(fig_save_path, 'dir')
    mkdir(fig_save_path);
end

% 2. 绘制ERP图（2行3列布局，适配5个事件类型）
fprintf('开始绘制群体ERP图...\n');
figure('Position', [100, 100, 1200, 800], 'Name', '群体ERP图');
for evt_idx = 1:length(event_types)
    subplot(box_size(1), box_size(2), evt_idx);  % 2行3列，索引1-5有效
    plot(ERP.times, squeeze(group_erp_data(:, :, evt_idx)));
    title(['群体ERP - ' event_types{evt_idx}], 'FontSize', 10);
    xlabel('时间 (ms)', 'FontSize', 9);
    ylabel('电压 (μV)', 'FontSize', 9);
    xlim(toi);  % 限定时间窗
    grid on;
    axhline(0, 'Color', 'k', 'LineStyle', '--');  % 画0基线
    set(gca, 'FontSize', 8);  % 调整坐标轴字体
end

% 3. 保存图片（支持多种格式）
saveas(gcf, fullfile(fig_save_path, 'group_erp_all_events.png'));
saveas(gcf, fullfile(fig_save_path, 'group_erp_all_events.fig'));
fprintf('群体ERP图已保存到：%s\n', fig_save_path);

%% ====================== 第五步：保存峰值数据 ======================
writetable(subject_peak_values, fullfile(output_path_root, 'subject_erp_peak_values.csv'));
fprintf('被试ERP峰值数据已保存到：%s\n', fullfile(output_path_root, 'subject_erp_peak_values.csv'));

%% ====================== 后续分析（TO-DO） ======================
% 可添加重复测量方差分析（RM-ANOVA）代码
% [p, tbl, stats] = ranova(subject_peak_values, 'ResponseVar', 'peak_value', 'WithinModel', 'event_type');

%% 辅助函数：画水平线（axhline）
function axhline(y, varargin)
    ax = gca;
    xlim = ax.XLim;
    plot(xlim, [y y], varargin{:});
    ax.XLim = xlim;
end