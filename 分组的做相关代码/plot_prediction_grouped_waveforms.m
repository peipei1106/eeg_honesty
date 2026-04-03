%% =========================================================
%  Prediction grouped waveform plots (bin-check excluded)
%  修正版：已修复“保存出来是空白图”问题
%
%  功能：
%  1) 只用平均值 diff_avg = high - low 分组
%  2) 7个电极 × 3个时间窗 都做
%  3) split: 50/50 与 30/30 都做
%  4) 每种 split 都画 LowGroup / HighGroup
%  5) 排除 bin_check_summary.xlsx 中 overall_check_ok ~= true 的被试
%  6) 图的风格尽量保持旧 plot_gerp.m 一致
%  7) 自动兼容单被试 prediction ERP 为 3 bins 或 9 bins
%% =========================================================

clear; clc; close all;

%% ===================== 路径配置（请改成你电脑上的真实路径） =====================
subject_level_file   = 'I:\output\prediction_grouped_final_320_350_380_binChecked\subject_level_results.xlsx';
bin_check_file       = 'I:\output\prediction_grouped_final_320_350_380_binChecked\check_logs\bin_check_summary.xlsx';
prediction_list_file = 'I:\output\prediction_erp_list.txt';
gerp_prediction_file = 'I:\output\GERP_prediction.erp';   % 若不存在，会自动退回用首个被试ERP当模板

% 建议这次用一个新文件夹，避免和之前空白图混在一起
result_root = 'I:\output\prediction_grouped_waveplots_binExcluded_v2';

% 你已确认：排除 bin check 失败者
exclude_failed_bincheck = true;
%% ==============================================================================

%% 与旧 plot_gerp 一致的绘图参数
channels = {'Fz', 'FCz', 'Cz', 'CPz', 'Pz', 'Oz', 'POz'};
toi = [-200 1000];

%% 分组参数
target_channels = {'Fz','FCz','Cz','CPz','Pz','POz','Oz'};
win_labels = {'320_500','350_500','380_500'};
split_methods = {'50_50','30_30'};

%% 检查环境
if exist('pop_loaderp', 'file') ~= 2
    error('没有找到 pop_loaderp。请先运行 eeglab 和 erplab，再运行本脚本。');
end
if exist('pop_ploterps', 'file') ~= 2
    error('没有找到 pop_ploterps。请先运行 eeglab 和 erplab，再运行本脚本。');
end

must_files = {subject_level_file, bin_check_file, prediction_list_file};
for i = 1:numel(must_files)
    if ~exist(must_files{i}, 'file')
        error('文件不存在：%s', must_files{i});
    end
end

if ~exist(result_root, 'dir')
    mkdir(result_root);
end

%% 建立输出文件夹：时间窗 / split
for w = 1:numel(win_labels)
    for s = 1:numel(split_methods)
        out_dir = fullfile(result_root, win_labels{w}, split_methods{s});
        if ~exist(out_dir, 'dir')
            mkdir(out_dir);
        end
    end
end

%% 读取表格
fprintf('读取表格...\n');
subject_tbl = readtable(subject_level_file, 'PreserveVariableNames', true);
bin_tbl     = readtable(bin_check_file, 'PreserveVariableNames', true);

subject_tbl.subject_id = string(subject_tbl.subject_id);
bin_tbl.subject_id     = string(bin_tbl.subject_id);

%% 读取 prediction ERP 名单
fprintf('读取 prediction ERP 名单...\n');
fid = fopen(prediction_list_file, 'r');
if fid == -1
    error('无法打开 prediction 名单文件：%s', prediction_list_file);
end
raw_lines = textscan(fid, '%s', 'Delimiter', '\n', 'Whitespace', '');
fclose(fid);

erp_lines = raw_lines{1};
erp_lines = erp_lines(~cellfun(@isempty, strtrim(erp_lines)));

if isempty(erp_lines)
    error('prediction 名单文件为空：%s', prediction_list_file);
end

% 从名单文件提取 subject_id 与 erp 路径
list_subject_ids = strings(numel(erp_lines), 1);
list_erp_paths   = strings(numel(erp_lines), 1);

for i = 1:numel(erp_lines)
    p = strtrim(erp_lines{i});
    list_erp_paths(i) = string(p);

    [~, erp_name, ~] = fileparts(p);
    tok = regexp(erp_name, '^(s\d+)_prediction$', 'tokens', 'once');
    if isempty(tok)
        error('无法从名单中的ERP文件名识别被试ID：%s', p);
    end
    list_subject_ids(i) = string(token_to_char(tok));
end

%% bin check 排除
if exclude_failed_bincheck
    if ~ismember('overall_check_ok', bin_tbl.Properties.VariableNames)
        error('bin_check_summary.xlsx 中缺少列：overall_check_ok');
    end

    ok_raw = bin_tbl.overall_check_ok;
    if islogical(ok_raw)
        ok_mask = ok_raw;
    elseif isnumeric(ok_raw)
        ok_mask = ok_raw == 1;
    elseif iscell(ok_raw) || isstring(ok_raw) || ischar(ok_raw)
        ok_mask = strcmpi(string(ok_raw), "true") | strcmpi(string(ok_raw), "1");
    else
        error('无法识别 overall_check_ok 的数据类型。');
    end

    valid_bin_subjects = bin_tbl.subject_id(ok_mask);
else
    valid_bin_subjects = bin_tbl.subject_id;
end

fprintf('bin check 通过人数：%d\n', numel(valid_bin_subjects));

%% 与 subject_level、prediction_list 取交集，并保留 prediction_list 的顺序
subject_ids_in_table = subject_tbl.subject_id;
common_ids = intersect(intersect(list_subject_ids, subject_ids_in_table), valid_bin_subjects);

keep_mask_list = ismember(list_subject_ids, common_ids);
ordered_subject_ids = list_subject_ids(keep_mask_list);
ordered_erp_paths   = list_erp_paths(keep_mask_list);

if isempty(ordered_subject_ids)
    error('交集后没有可用被试。请检查：名单文件、subject_level_results.xlsx、bin_check_summary.xlsx');
end

% 将 subject_tbl 重排到与 prediction_list 一致
[tf_subject, loc_subject] = ismember(ordered_subject_ids, subject_tbl.subject_id);
if any(~tf_subject)
    error('有被试在 subject_level_results.xlsx 中找不到。');
end
subject_tbl_ordered = subject_tbl(loc_subject, :);

fprintf('最终纳入作图人数：%d\n', numel(ordered_subject_ids));

%% 读取模板 ERP
ERP_template = [];
template_source = "";

if exist(gerp_prediction_file, 'file')
    try
        ERP_template = pop_loaderp('filename', gerp_prediction_file);
        template_source = "GERP_prediction.erp";
        fprintf('已载入模板：%s\n', gerp_prediction_file);
    catch ME
        warning('GERP_prediction.erp 读取失败，将退回首个被试ERP作为模板。原因：%s', ME.message);
    end
end

if isempty(ERP_template)
    if ~exist(char(ordered_erp_paths(1)), 'file')
        error('模板ERP不存在，且首个被试ERP也不存在：%s', ordered_erp_paths(1));
    end
    ERP_template = pop_loaderp('filename', char(ordered_erp_paths(1)));
    template_source = "first_subject_prediction.erp";
    fprintf('已载入模板：首个被试ERP\n');
end

%% 读取首个被试ERP，确认维度，并判断是3-bin还是9-bin
ERP_first = pop_loaderp('filename', char(ordered_erp_paths(1)));
n_bins_first = size(ERP_first.bindata, 3);

if n_bins_first < 3
    error('prediction ERP 的bin数少于3，无法提取低/中/高金额。');
end

n_chan_total = size(ERP_first.bindata, 1);
n_time = size(ERP_first.bindata, 2);

if n_bins_first >= 9
    prediction_mode = '9bin';
    fprintf('检测到单被试 prediction ERP 为 9 bins，将按 1:3 / 4:6 / 7:9 合成低/中/高金额。\n');
else
    prediction_mode = '3bin';
    fprintf('检测到单被试 prediction ERP 为 3 bins，将直接使用 bin1/bin2/bin3 作为低/中/高金额。\n');
end

%% 找到旧图中要画的7个通道索引（以模板ERP为准）
plot_chan_indices = nan(1, numel(channels));
for ch = 1:numel(channels)
    idx = find(strcmpi({ERP_template.chanlocs.labels}, channels{ch}), 1);
    if isempty(idx)
        error('模板ERP中找不到通道：%s', channels{ch});
    end
    plot_chan_indices(ch) = idx;
end

%% 预加载所有被试 prediction ERP，并得到 low/mid/high 三条件
% subj_comp_data: C x T x 3 x N
N = numel(ordered_subject_ids);
subj_comp_data = nan(n_chan_total, n_time, 3, N);

fprintf('\n开始逐被试读取 prediction ERP 并提取低/中/高金额...\n');
for i = 1:N
    erp_path = char(ordered_erp_paths(i));
    if ~exist(erp_path, 'file')
        error('ERP文件不存在：%s', erp_path);
    end

    ERP = pop_loaderp('filename', erp_path);
    n_bins_this = size(ERP.bindata, 3);

    if strcmp(prediction_mode, '9bin')
        if n_bins_this < 9
            error('%s 的 prediction ERP bin 数少于9，但当前模式为9-bin。', ordered_subject_ids(i));
        end

        low_wave  = mean(ERP.bindata(:,:,1:3), 3, 'omitnan');
        mid_wave  = mean(ERP.bindata(:,:,4:6), 3, 'omitnan');
        high_wave = mean(ERP.bindata(:,:,7:9), 3, 'omitnan');

    else
        if n_bins_this < 3
            error('%s 的 prediction ERP bin 数少于3。', ordered_subject_ids(i));
        end

        low_wave  = ERP.bindata(:,:,1);
        mid_wave  = ERP.bindata(:,:,2);
        high_wave = ERP.bindata(:,:,3);
    end

    subj_comp_data(:,:,1,i) = low_wave;
    subj_comp_data(:,:,2,i) = mid_wave;
    subj_comp_data(:,:,3,i) = high_wave;

    if mod(i, 10) == 0 || i == N
        fprintf('  已读取 %d / %d\n', i, N);
    end
end

%% 记录分组摘要
group_log_rows = {};

%% 主循环：7电极 × 3时间窗 × 2split × 2group
fprintf('\n开始生成84张图...\n');

for c = 1:numel(target_channels)
    group_by_ch = target_channels{c};

    for w = 1:numel(win_labels)
        wl = win_labels{w};
        diff_var = [group_by_ch '_diff_avg_' wl];

        if ~ismember(diff_var, subject_tbl_ordered.Properties.VariableNames)
            warning('缺少列：%s，跳过该组合。', diff_var);
            continue;
        end

        x_all = subject_tbl_ordered.(diff_var);

        for s = 1:numel(split_methods)
            split_name = split_methods{s};

            if strcmp(split_name, '50_50')
                grp = make_group_half(x_all);
            elseif strcmp(split_name, '30_30')
                grp = make_group_30_30(x_all);
            else
                error('未知 split 方法：%s', split_name);
            end

            out_dir = fullfile(result_root, wl, split_name);

            for g = 1:2
                if g == 1
                    gname = 'LowGroup';
                else
                    gname = 'HighGroup';
                end

                member_mask = grp == g;
                member_ids  = ordered_subject_ids(member_mask);
                member_n    = sum(member_mask);

                group_log_rows(end+1,:) = {group_by_ch, wl, split_name, gname, member_n, strjoin(cellstr(member_ids), '; ')}; %#ok<AGROW>

                if member_n < 2
                    warning('人数不足，跳过：GroupBy=%s | Window=%s | Split=%s | Group=%s | n=%d', ...
                        group_by_ch, wl, split_name, gname, member_n);
                    continue;
                end

                % 取本组被试的三条件波形
                grp_data = subj_comp_data(:,:,:,member_mask);   % C x T x 3 x n

                % 组平均与 SEM
                mean_data = mean(grp_data, 4, 'omitnan');       % C x T x 3
                sem_data  = std(grp_data, 0, 4, 'omitnan') ./ sqrt(member_n);   % C x T x 3

                % 生成ERP结构用于画图
                ERP_plot = ERP_template;
                ERP_plot.bindata = mean_data;
                ERP_plot.binerror = sem_data;
                ERP_plot.nbin = 3;
                ERP_plot.bindescr = {'低金额','中金额','高金额'};
                ERP_plot.erpname = sprintf('Prediction_GroupBy_%s_%s_%s_%s', group_by_ch, wl, split_name, gname);

                % 文件名
                fig_name = sprintf('Prediction_GroupBy_%s_%s_%s_%s.png', group_by_ch, wl, split_name, gname);
                save_file = fullfile(out_dir, fig_name);

                try
                    plot_GERP_figure_custom(ERP_plot, plot_chan_indices, toi, save_file, ...
                        sprintf('Prediction | GroupBy %s | %s | %s | %s | n=%d', ...
                        group_by_ch, strrep(wl,'_','-'), split_name, gname, member_n));

                    fprintf('✓ %s | %s | %s | %s | n=%d\n', group_by_ch, wl, split_name, gname, member_n);
                catch ME
                    warning('作图失败：%s | %s | %s | %s\n原因：%s', group_by_ch, wl, split_name, gname, ME.message);
                end
            end
        end
    end
end

%% 保存分组日志
group_log_tbl = cell2table(group_log_rows, ...
    'VariableNames', {'GroupByChannel','Window','SplitMethod','Group','N','SubjectIDs'});
group_log_file = fullfile(result_root, 'group_membership_log.xlsx');
writetable(group_log_tbl, group_log_file, 'Sheet', 'group_membership');

%% 保存说明
readme_file = fullfile(result_root, 'README_prediction_grouped_waveplots.txt');
fid = fopen(readme_file, 'w', 'n', 'UTF-8');
if fid ~= -1
    fprintf(fid, 'Prediction grouped waveform plots\n\n');
    fprintf(fid, '模板来源：%s\n', template_source);
    fprintf(fid, 'subject_level_results：%s\n', subject_level_file);
    fprintf(fid, 'bin_check_summary：%s\n', bin_check_file);
    fprintf(fid, 'prediction ERP list：%s\n', prediction_list_file);
    fprintf(fid, 'GERP prediction template：%s\n', gerp_prediction_file);
    fprintf(fid, '排除bin检查失败被试：%d\n\n', exclude_failed_bincheck);

    fprintf(fid, '分组规则：\n');
    fprintf(fid, '1) 指标：平均值 diff_avg = high - low\n');
    fprintf(fid, '2) 电极：Fz, FCz, Cz, CPz, Pz, POz, Oz\n');
    fprintf(fid, '3) 时间窗：320-500, 350-500, 380-500\n');
    fprintf(fid, '4) split：50/50, 30/30\n');
    fprintf(fid, '5) 每种 split 都画 LowGroup / HighGroup\n\n');

    fprintf(fid, 'prediction 三条件提取方式：\n');
    if strcmp(prediction_mode, '9bin')
        fprintf(fid, '低金额 = bins 1:3 平均\n');
        fprintf(fid, '中金额 = bins 4:6 平均\n');
        fprintf(fid, '高金额 = bins 7:9 平均\n\n');
    else
        fprintf(fid, '低金额 = bin 1\n');
        fprintf(fid, '中金额 = bin 2\n');
        fprintf(fid, '高金额 = bin 3\n\n');
    end

    fprintf(fid, '图的显示内容：\n');
    fprintf(fid, '每张图都显示7个电极面板：Fz, FCz, Cz, CPz, Pz, Oz, POz\n');
    fprintf(fid, '文件名里的 GroupBy_X 表示“按哪个电极分组”，不表示图里只画该电极。\n\n');

    fprintf(fid, '输出文件夹结构：\n');
    fprintf(fid, 'result_root / 时间窗 / split / 各png图\n');
    fprintf(fid, '另外保存 group_membership_log.xlsx 记录每个图对应的被试名单。\n');
    fclose(fid);
end

fprintf('\n全部完成。\n');
fprintf('结果总文件夹：%s\n', result_root);
fprintf('分组日志：%s\n', group_log_file);
fprintf('说明文件：%s\n', readme_file);

%% ===================== 局部函数 =====================

function grp = make_group_half(x)
    grp = nan(size(x));
    valid = ~isnan(x);
    xv = x(valid);

    [~, ord] = sort(xv);
    n = numel(xv);
    cut = floor(n/2);

    tmp = nan(n,1);
    tmp(ord(1:cut)) = 1;       % LowGroup
    tmp(ord(cut+1:end)) = 2;   % HighGroup

    grp(valid) = tmp;
end

function grp = make_group_30_30(x)
    grp = nan(size(x));
    valid = ~isnan(x);
    xv = x(valid);

    [~, ord] = sort(xv);
    n = numel(xv);
    k = floor(n * 0.3);

    tmp = nan(n,1);
    if k >= 1
        tmp(ord(1:k)) = 1;                 % LowGroup
        tmp(ord(end-k+1:end)) = 2;         % HighGroup
    end

    grp(valid) = tmp;
end

function plot_GERP_figure_custom(ERP, chan_indices, toi, save_file, ttl)
    % 记录调用前已有的 figure
    figs_before = findall(0, 'Type', 'figure');

    n_chan = numel(chan_indices);
    box_size = [ceil(n_chan/3), 3];

    % 让 pop_ploterps 自己生成真正的图窗
    pop_ploterps(ERP, 1:3, chan_indices, ...
        'Axsize', [0.05 0.08], ...
        'BinNum', 'off', ...
        'Blc', [num2str(min(toi)) ' 0'], ...
        'Box', box_size, ...
        'ChLabel', 'on', ...
        'SEM', 'on', ...
        'FontSizeChan', 10, ...
        'FontSizeLeg', 12, ...
        'FontSizeTicks', 10, ...
        'LegPos', 'bottom', ...
        'LineWidth', 2, ...
        'Maximize', 'on', ...
        'Style', 'Classic', ...
        'Transparency', 0.8, ...
        'xscale', [toi(1) toi(2) toi(1):100:toi(2)]);

    drawnow;

    % 找到新生成的图窗
    figs_after = findall(0, 'Type', 'figure');
    new_figs = setdiff(figs_after, figs_before);

    if isempty(new_figs)
        fig_to_save = gcf;
    else
        % 一般取最新打开的那个
        [~, idx] = max(double(new_figs));
        fig_to_save = new_figs(idx);
    end

    figure(fig_to_save);

    % 加标题
    try
        sgtitle(ttl, 'Interpreter', 'none', 'FontSize', 14);
    catch
        annotation('textbox', [0 0.96 1 0.04], 'String', ttl, ...
            'EdgeColor', 'none', 'HorizontalAlignment', 'center', ...
            'Interpreter', 'none', 'FontSize', 14);
    end

    drawnow;

    % 保存真正有内容的图窗
    exportgraphics(fig_to_save, save_file, 'Resolution', 300);

    % 关闭该图窗
    close(fig_to_save);
end

function out = token_to_char(tok)
    if iscell(tok)
        out = tok{1};
    else
        out = tok;
    end
end