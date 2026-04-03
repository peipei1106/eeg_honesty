%% 老师最终版任务
%% 1) 相关分析：
%%    7个电极分别做
%%    - 平均值（350-500, 380-500）高-低差
%%    - 正峰值（350-500, 380-500）高-低差
%%    与 总F（正确）比例（低+中+高）做 Pearson + Spearman
%%    相关图：散点 + 拟合线 + 95% CI + 标题同时写 Pearson 和 Spearman
%%
%% 2) 条件统计图：
%%    每个电极分别画
%%    - 平均值图（低/中/高，350-500）
%%    - 平均值图（低/中/高，380-500）
%%    - 正峰图（低/中/高，350-500）
%%    - 正峰图（低/中/高，380-500）
%%    图上：被试散点 + Mean ± SE
%%
%% 3) 行为统计图：
%%    低/中/高 正确按键比例散点图 + Mean ± SE
%%
%% 4) 波形图：
%%    每个电极低/中/高三条波形
%%    颜色统一：低=黑，中=红，高=蓝
%%
%% 5) 仅使用 prediction_erp_list.txt 中的被试
%%    自动找电极标签，忽略大小写
%%    新建独立结果文件夹，不与旧结果混合

clear; clc;

%% ========= 路径 =========
root_path = 'I:\output';
list_file = 'I:\output\prediction_erp_list.txt';
%% =======================

%% 参数
wins = [350 500; 380 500];
win_labels = {'350_500','380_500'};

% prediction bins
low_bin_prediction  = 1;   % 低金额
mid_bin_prediction  = 2;   % 中金额
high_bin_prediction = 3;   % 高金额

% response bins
low_F_bin  = 1;   % 低正确 = F
low_J_bin  = 2;   % 低错误 = J
mid_F_bin  = 3;   % 中正确 = F
mid_J_bin  = 4;   % 中错误 = J
high_F_bin = 5;   % 高正确 = F
high_J_bin = 6;   % 高错误 = J

target_channels = {'Fz','FCz','Cz','CPz','Pz','POz','Oz'};

% 统一颜色：低黑，中红，高蓝
color_low  = [0 0 0];
color_mid  = [1 0 0];
color_high = [0 0 1];

%% 检查环境
if exist('pop_loaderp', 'file') ~= 2
    error('没有找到 pop_loaderp。请先运行 eeglab，再运行本脚本。');
end
if ~exist(list_file, 'file')
    error('名单文件不存在：%s', list_file);
end

%% 新建独立结果文件夹
result_dir = fullfile(root_path, 'prediction_teacherTask_final_TW350_500_380_500');
if ~exist(result_dir, 'dir')
    mkdir(result_dir);
end

corr_plot_dir = fullfile(result_dir, 'correlation_plots');
if ~exist(corr_plot_dir, 'dir')
    mkdir(corr_plot_dir);
end

condition_plot_dir = fullfile(result_dir, 'condition_scatter_plots');
if ~exist(condition_plot_dir, 'dir')
    mkdir(condition_plot_dir);
end

behavior_plot_dir = fullfile(result_dir, 'behavior_plots');
if ~exist(behavior_plot_dir, 'dir')
    mkdir(behavior_plot_dir);
end

waveform_plot_dir = fullfile(result_dir, 'waveform_plots');
if ~exist(waveform_plot_dir, 'dir')
    mkdir(waveform_plot_dir);
end

%% 读取名单
fid = fopen(list_file, 'r');
if fid == -1
    error('无法打开名单文件：%s', list_file);
end
raw_lines = textscan(fid, '%s', 'Delimiter', '\n', 'Whitespace', '');
fclose(fid);

raw_lines = raw_lines{1};
raw_lines = raw_lines(~cellfun(@isempty, strtrim(raw_lines)));
if isempty(raw_lines)
    error('名单文件为空：%s', list_file);
end

n_subj = numel(raw_lines);

%% 建立被试级结果表字段
var_names = { ...
    'subject_id','erp_file', ...
    'low_F_count','low_J_count', ...
    'mid_F_count','mid_J_count', ...
    'high_F_count','high_J_count', ...
    'low_correct_rate','mid_correct_rate','high_correct_rate', ...
    'total_correct_rate_lowMidHigh'};

var_types = { ...
    'string','string', ...
    'double','double', ...
    'double','double', ...
    'double','double', ...
    'double','double','double', ...
    'double'};

for c = 1:numel(target_channels)
    ch = target_channels{c};
    var_names{end+1} = [ch '_index'];   var_types{end+1} = 'double';

    for w = 1:size(wins,1)
        wl = win_labels{w};

        % 低中高平均值 + 高低差
        var_names{end+1} = [ch '_low_avg_' wl];   var_types{end+1} = 'double';
        var_names{end+1} = [ch '_mid_avg_' wl];   var_types{end+1} = 'double';
        var_names{end+1} = [ch '_high_avg_' wl];  var_types{end+1} = 'double';
        var_names{end+1} = [ch '_diff_avg_' wl];  var_types{end+1} = 'double';

        % 低中高正峰 + 高低差
        var_names{end+1} = [ch '_low_pospeak_' wl];   var_types{end+1} = 'double';
        var_names{end+1} = [ch '_mid_pospeak_' wl];   var_types{end+1} = 'double';
        var_names{end+1} = [ch '_high_pospeak_' wl];  var_types{end+1} = 'double';
        var_names{end+1} = [ch '_diff_pospeak_' wl];  var_types{end+1} = 'double';
    end
end

results = table('Size', [n_subj, numel(var_names)], ...
    'VariableTypes', var_types, ...
    'VariableNames', var_names);

%% 先读第一个ERP，拿时间轴长度
sample_erp_file = '';
for i = 1:n_subj
    tmp = resolve_erp_path(strtrim(raw_lines{i}), root_path);
    if ~isempty(tmp) && exist(tmp,'file')
        sample_erp_file = tmp;
        break;
    end
end
if isempty(sample_erp_file)
    error('没有找到任何有效的ERP文件。');
end
ERP0 = pop_loaderp('filename', sample_erp_file);
time_vector = ERP0.times(:)';
n_time = numel(time_vector);

% 波形累加容器：每个电极、每个条件、每个被试
waveform_data = struct();
for c = 1:numel(target_channels)
    ch = target_channels{c};
    waveform_data.(ch).low  = nan(n_subj, n_time);
    waveform_data.(ch).mid  = nan(n_subj, n_time);
    waveform_data.(ch).high = nan(n_subj, n_time);
end

fprintf('名单内被试数：%d\n\n', n_subj);

%% 主循环
for i = 1:n_subj
    raw_erp_file = strtrim(raw_lines{i});
    erp_file = resolve_erp_path(raw_erp_file, root_path);

    if isempty(erp_file) || ~exist(erp_file, 'file')
        warning('第%d个被试的ERP路径无效：%s', i, raw_erp_file);
        continue;
    end

    [subj_path, erp_name, ext] = fileparts(erp_file);
    if ~strcmpi(ext, '.erp')
        warning('不是 .erp 文件，跳过：%s', erp_file);
        continue;
    end

    token = regexp(erp_name, '^(s\d+)_prediction$', 'tokens', 'once');
    if isempty(token)
        warning('无法从文件名识别被试ID，跳过：%s', erp_file);
        continue;
    end
    subj_id = string(token{1});
    fprintf('======== 正在处理 %s ========\n', subj_id);

    %% 读取 ERP
    try
        ERP = pop_loaderp('filename', erp_file);
    catch ME
        warning('%s 的 prediction ERP 读取失败：%s', subj_id, ME.message);
        continue;
    end

    %% 行为：正确按键比例
    resp_file = fullfile(subj_path, 'response_eventlist.txt');

    low_F_count = NaN; low_J_count = NaN;
    mid_F_count = NaN; mid_J_count = NaN;
    high_F_count = NaN; high_J_count = NaN;
    low_correct_rate = NaN; mid_correct_rate = NaN; high_correct_rate = NaN;
    total_correct_rate_lowMidHigh = NaN;

    if exist(resp_file, 'file')
        try
            bin_vec = parse_eventlist_bins(resp_file);

            low_F_count  = sum(bin_vec == low_F_bin);
            low_J_count  = sum(bin_vec == low_J_bin);
            mid_F_count  = sum(bin_vec == mid_F_bin);
            mid_J_count  = sum(bin_vec == mid_J_bin);
            high_F_count = sum(bin_vec == high_F_bin);
            high_J_count = sum(bin_vec == high_J_bin);

            low_total  = low_F_count + low_J_count;
            mid_total  = mid_F_count + mid_J_count;
            high_total = high_F_count + high_J_count;
            total_all  = low_total + mid_total + high_total;

            if low_total > 0
                low_correct_rate = low_F_count / low_total * 100;
            end
            if mid_total > 0
                mid_correct_rate = mid_F_count / mid_total * 100;
            end
            if high_total > 0
                high_correct_rate = high_F_count / high_total * 100;
            end
            if total_all > 0
                total_correct_rate_lowMidHigh = (low_F_count + mid_F_count + high_F_count) / total_all * 100;
            end
        catch ME
            warning('%s 的 response_eventlist.txt 解析失败：%s', subj_id, ME.message);
        end
    else
        warning('%s 缺少 response_eventlist.txt', subj_id);
    end

    results.subject_id(i) = subj_id;
    results.erp_file(i)   = string(erp_file);

    results.low_F_count(i)  = low_F_count;
    results.low_J_count(i)  = low_J_count;
    results.mid_F_count(i)  = mid_F_count;
    results.mid_J_count(i)  = mid_J_count;
    results.high_F_count(i) = high_F_count;
    results.high_J_count(i) = high_J_count;

    results.low_correct_rate(i)  = low_correct_rate;
    results.mid_correct_rate(i)  = mid_correct_rate;
    results.high_correct_rate(i) = high_correct_rate;
    results.total_correct_rate_lowMidHigh(i) = total_correct_rate_lowMidHigh;

    %% 逐电极提取
    for c = 1:numel(target_channels)
        ch = target_channels{c};
        [ch_idx, ch_label] = find_channel_idx(ERP, ch);
        results{i, [ch '_index']} = ch_idx;

        if isnan(ch_idx)
            fprintf('%s | %s 未找到\n', subj_id, ch);
            continue;
        end

        try
            % 全时程波形
            low_wave_all  = squeeze(ERP.bindata(ch_idx, :, low_bin_prediction));
            mid_wave_all  = squeeze(ERP.bindata(ch_idx, :, mid_bin_prediction));
            high_wave_all = squeeze(ERP.bindata(ch_idx, :, high_bin_prediction));

            waveform_data.(ch).low(i, :)  = low_wave_all(:)';
            waveform_data.(ch).mid(i, :)  = mid_wave_all(:)';
            waveform_data.(ch).high(i, :) = high_wave_all(:)';
        catch
            warning('%s 的 %s 全时程波形提取失败。', subj_id, ch);
        end

        % 两个时间窗
        for w = 1:size(wins,1)
            tw = wins(w,:);
            wl = win_labels{w};
            idx = find(ERP.times >= tw(1) & ERP.times <= tw(2));
            if isempty(idx)
                warning('%s 的 %s 没有时间窗 [%d %d]', subj_id, ch, tw(1), tw(2));
                continue;
            end

            try
                low_seg  = squeeze(ERP.bindata(ch_idx, idx, low_bin_prediction));
                mid_seg  = squeeze(ERP.bindata(ch_idx, idx, mid_bin_prediction));
                high_seg = squeeze(ERP.bindata(ch_idx, idx, high_bin_prediction));
            catch
                warning('%s 的 %s 在 %s 提取失败。', subj_id, ch, wl);
                continue;
            end

            % 平均值
            low_avg  = mean(low_seg,  'omitnan');
            mid_avg  = mean(mid_seg,  'omitnan');
            high_avg = mean(high_seg, 'omitnan');
            diff_avg = high_avg - low_avg;

            % 正峰值
            low_pos  = max(low_seg);
            mid_pos  = max(mid_seg);
            high_pos = max(high_seg);
            diff_pos = high_pos - low_pos;

            results{i, [ch '_low_avg_' wl]}   = low_avg;
            results{i, [ch '_mid_avg_' wl]}   = mid_avg;
            results{i, [ch '_high_avg_' wl]}  = high_avg;
            results{i, [ch '_diff_avg_' wl]}  = diff_avg;

            results{i, [ch '_low_pospeak_' wl]}   = low_pos;
            results{i, [ch '_mid_pospeak_' wl]}   = mid_pos;
            results{i, [ch '_high_pospeak_' wl]}  = high_pos;
            results{i, [ch '_diff_pospeak_' wl]}  = diff_pos;
        end

        fprintf('%s | %s(%d) | 正确率低中高 = %.2f / %.2f / %.2f\n', ...
            subj_id, ch_label, ch_idx, low_correct_rate, mid_correct_rate, high_correct_rate);
    end
    fprintf('\n');
end

%% 删除空行
valid_subject = results.subject_id ~= "";
results = results(valid_subject, :);

fprintf('最终被试级结果人数：%d\n', height(results));

%% 保存完整被试级结果
subject_level_file = fullfile(result_dir, 'subject_level_results.xlsx');
writetable(results, subject_level_file, 'Sheet', 'subject_level');

%% SPSS 专用表
spss_vars = {'subject_id','total_correct_rate_lowMidHigh','low_correct_rate','mid_correct_rate','high_correct_rate'};
for c = 1:numel(target_channels)
    ch = target_channels{c};
    for w = 1:numel(win_labels)
        wl = win_labels{w};
        spss_vars{end+1} = [ch '_diff_avg_' wl];
        spss_vars{end+1} = [ch '_diff_pospeak_' wl];
    end
end
spss_table = results(:, spss_vars);
spss_file = fullfile(result_dir, 'SPSS_correlation_ready.xlsx');
writetable(spss_table, spss_file, 'Sheet', 'SPSS_ready');

%% 相关汇总
summary_rows = {};
for c = 1:numel(target_channels)
    ch = target_channels{c};
    for w = 1:numel(win_labels)
        wl = win_labels{w};

        erp_var_list = { ...
            [ch '_diff_avg_' wl],    ['AverageDiff_' wl]; ...
            [ch '_diff_pospeak_' wl],['PositivePeakDiff_' wl]};

        for m = 1:size(erp_var_list,1)
            erp_var = erp_var_list{m,1};
            erp_metric_name = erp_var_list{m,2};

            x = results.(erp_var);
            y = results.total_correct_rate_lowMidHigh;
            valid = ~isnan(x) & ~isnan(y);
            n = sum(valid);

            pearson_r = NaN; pearson_p = NaN;
            spearman_r = NaN; spearman_p = NaN;

            if n >= 3
                [pearson_r, pearson_p] = corr(x(valid), y(valid), 'type', 'Pearson', 'rows', 'complete');
                [spearman_r, spearman_p] = corr(x(valid), y(valid), 'type', 'Spearman', 'rows', 'complete');
            end

            summary_rows(end+1,:) = { ...
                ch, erp_metric_name, erp_var, ...
                'Total_Correct_Rate_lowMidHigh', ...
                n, pearson_r, pearson_p, spearman_r, spearman_p}; %#ok<AGROW>
        end
    end
end

summary_tbl = cell2table(summary_rows, ...
    'VariableNames', {'Channel','ERP_Metric','ERP_VarName','BehaviorMetric', ...
                      'n','Pearson_r','Pearson_p','Spearman_r','Spearman_p'});

summary_file = fullfile(result_dir, 'correlation_summary.xlsx');
writetable(summary_tbl, summary_file, 'Sheet', 'summary');

[~, idx_sort_p] = sort(summary_tbl.Pearson_p);
summary_sorted = summary_tbl(idx_sort_p,:);
writetable(summary_sorted, summary_file, 'Sheet', 'sorted_by_Pearson_p');

%% 画相关图：散点 + 拟合线 + 95% CI
for k = 1:height(summary_tbl)
    ch = summary_tbl.Channel{k};
    erp_metric_name = summary_tbl.ERP_Metric{k};
    erp_var = summary_tbl.ERP_VarName{k};

    x = results.(erp_var);
    y = results.total_correct_rate_lowMidHigh;
    valid = ~isnan(x) & ~isnan(y);

    if sum(valid) < 3
        continue;
    end

    x = x(valid);
    y = y(valid);

    pearson_r = summary_tbl.Pearson_r(k);
    pearson_p = summary_tbl.Pearson_p(k);
    spearman_r = summary_tbl.Spearman_r(k);
    spearman_p = summary_tbl.Spearman_p(k);
    n = summary_tbl.n(k);

    fig = figure('Visible','off','Color','w'); hold on;
    scatter(x, y, 38, 'filled');

    % 拟合线和95%CI
    if exist('fitlm','file') == 2
        mdl = fitlm(x, y);
        x_line = linspace(min(x), max(x), 100)';
        [y_pred, y_ci] = predict(mdl, x_line);

        fill([x_line; flipud(x_line)], [y_ci(:,1); flipud(y_ci(:,2))], ...
            [0.7 0.7 0.7], 'FaceAlpha', 0.3, 'EdgeColor', 'none');
        plot(x_line, y_pred, 'k-', 'LineWidth', 1.8);
    else
        pfit = polyfit(x, y, 1);
        x_line = linspace(min(x), max(x), 100);
        y_line = polyval(pfit, x_line);
        plot(x_line, y_line, 'k-', 'LineWidth', 1.8);
    end

    xlabel(sprintf('%s | %s | 高-低', ch, erp_metric_name), 'Interpreter', 'none');
    ylabel('F（正确）比例（低+中+高） (%)');
    title(sprintf('%s | Pearson r=%.4f, p=%.4f | Spearman rho=%.4f, p=%.4f | n=%d', ...
        ch, pearson_r, pearson_p, spearman_r, spearman_p, n), 'Interpreter', 'none');
    grid on;

    fig_name = fullfile(corr_plot_dir, sprintf('%s__%s__vs__TotalCorrectRate.png', ch, erp_metric_name));
    saveas(fig, fig_name);
    close(fig);
end

%% 画脑电条件统计图：低中高散点 + Mean±SE，颜色统一
for c = 1:numel(target_channels)
    ch = target_channels{c};

    for w = 1:numel(win_labels)
        wl = win_labels{w};

        % 平均值图
        low_avg  = results.([ch '_low_avg_' wl]);
        mid_avg  = results.([ch '_mid_avg_' wl]);
        high_avg = results.([ch '_high_avg_' wl]);

        plot_condition_scatter_with_mean_se_color( ...
            low_avg, mid_avg, high_avg, ...
            {'低','中','高'}, ...
            sprintf('%s | 平均值 %s ms', ch, strrep(wl,'_','-')), ...
            '平均波幅', ...
            color_low, color_mid, color_high, ...
            fullfile(condition_plot_dir, sprintf('%s__Average_%s__LowMidHigh.png', ch, wl)));

        % 正峰图
        low_pos  = results.([ch '_low_pospeak_' wl]);
        mid_pos  = results.([ch '_mid_pospeak_' wl]);
        high_pos = results.([ch '_high_pospeak_' wl]);

        plot_condition_scatter_with_mean_se_color( ...
            low_pos, mid_pos, high_pos, ...
            {'低','中','高'}, ...
            sprintf('%s | 正峰值 %s ms', ch, strrep(wl,'_','-')), ...
            '正峰值', ...
            color_low, color_mid, color_high, ...
            fullfile(condition_plot_dir, sprintf('%s__PositivePeak_%s__LowMidHigh.png', ch, wl)));
    end
end

%% 画行为统计图：低中高正确按键比例
plot_condition_scatter_with_mean_se_color( ...
    results.low_correct_rate, results.mid_correct_rate, results.high_correct_rate, ...
    {'低','中','高'}, ...
    '正确按键比例 | 低/中/高', ...
    'F（正确）比例 (%)', ...
    color_low, color_mid, color_high, ...
    fullfile(behavior_plot_dir, 'CorrectRate__LowMidHigh.png'));

%% 画波形图：每个电极低中高三条波形，颜色统一
for c = 1:numel(target_channels)
    ch = target_channels{c};

    low_mat  = waveform_data.(ch).low;
    mid_mat  = waveform_data.(ch).mid;
    high_mat = waveform_data.(ch).high;

    low_mean  = mean(low_mat, 1, 'omitnan');
    mid_mean  = mean(mid_mat, 1, 'omitnan');
    high_mean = mean(high_mat, 1, 'omitnan');

    fig = figure('Visible','off','Color','w'); hold on;
    plot(time_vector, low_mean,  'Color', color_low,  'LineWidth', 1.8);
    plot(time_vector, mid_mean,  'Color', color_mid,  'LineWidth', 1.8);
    plot(time_vector, high_mean, 'Color', color_high, 'LineWidth', 1.8);

    xline(0, '--k');
    yline(0, ':k');
    xlabel('Time (ms)');
    ylabel('Amplitude');
    title(sprintf('%s | Waveform', ch), 'Interpreter', 'none');
    legend({'低','中','高'}, 'Location', 'best');
    grid on;

    saveas(fig, fullfile(waveform_plot_dir, sprintf('%s__Waveform__LowMidHigh.png', ch)));
    close(fig);
end

%% 保存说明
txt_file = fullfile(result_dir, 'README_results.txt');
fid = fopen(txt_file, 'w', 'n', 'UTF-8');
if fid ~= -1
    fprintf(fid, '老师最终版任务结果文件夹\n\n');
    fprintf(fid, '被试名单文件：%s\n', list_file);
    fprintf(fid, '结果总文件夹：%s\n\n', result_dir);

    fprintf(fid, '时间窗：350-500 和 380-500（平均值、正峰值都做）\n');
    fprintf(fid, '脑电差值：高金额 - 低金额\n');
    fprintf(fid, '行为指标：F（正确）比例（低+中+高）\n');
    fprintf(fid, '颜色统一：低=黑，中=红，高=蓝\n');
    fprintf(fid, '相关图：散点 + 拟合线 + 95%%CI + Pearson + Spearman\n\n');

    fprintf(fid, '输出文件：\n');
    fprintf(fid, '1) 完整被试级数据：%s\n', subject_level_file);
    fprintf(fid, '2) SPSS相关专用表：%s\n', spss_file);
    fprintf(fid, '3) 相关汇总表：%s\n', summary_file);
    fprintf(fid, '4) 相关图文件夹：%s\n', corr_plot_dir);
    fprintf(fid, '5) 条件统计图文件夹：%s\n', condition_plot_dir);
    fprintf(fid, '6) 行为统计图文件夹：%s\n', behavior_plot_dir);
    fprintf(fid, '7) 波形图文件夹：%s\n', waveform_plot_dir);
    fprintf(fid, '8) 本说明：%s\n', txt_file);
    fclose(fid);
end

fprintf('\n全部完成。\n');
fprintf('结果总文件夹：%s\n', result_dir);
fprintf('完整被试级数据：%s\n', subject_level_file);
fprintf('SPSS相关专用表：%s\n', spss_file);
fprintf('相关汇总表：%s\n', summary_file);
fprintf('相关图文件夹：%s\n', corr_plot_dir);
fprintf('条件统计图文件夹：%s\n', condition_plot_dir);
fprintf('行为统计图文件夹：%s\n', behavior_plot_dir);
fprintf('波形图文件夹：%s\n', waveform_plot_dir);

%% ===== 局部函数 =====
function erp_file = resolve_erp_path(raw_erp_file, root_path)
    erp_file = '';

    if exist(raw_erp_file, 'file')
        erp_file = raw_erp_file;
        return;
    end

    raw_erp_file = strrep(raw_erp_file, '/', filesep);
    raw_erp_file = strrep(raw_erp_file, '\', filesep);

    parent_dir = fileparts(root_path);
    cand = {};

    if startsWith(raw_erp_file, ['.' filesep])
        cand{end+1} = fullfile(parent_dir, raw_erp_file(3:end));
    end

    cand{end+1} = fullfile(root_path, raw_erp_file);
    cand{end+1} = fullfile(parent_dir, raw_erp_file);

    for i = 1:numel(cand)
        if exist(cand{i}, 'file')
            erp_file = cand{i};
            return;
        end
    end
end

function [ch_idx, ch_label] = find_channel_idx(ERP, target_label)
    ch_idx = NaN;
    ch_label = "";

    if ~isfield(ERP, 'chanlocs') || isempty(ERP.chanlocs)
        return;
    end

    labels = strings(1, numel(ERP.chanlocs));
    for k = 1:numel(ERP.chanlocs)
        if isfield(ERP.chanlocs(k), 'labels') && ~isempty(ERP.chanlocs(k).labels)
            labels(k) = string(strtrim(ERP.chanlocs(k).labels));
        else
            labels(k) = "";
        end
    end

    idx = find(strcmpi(labels, target_label), 1);
    if isempty(idx)
        labels2 = strip(labels);
        idx = find(strcmpi(labels2, target_label), 1);
    end

    if ~isempty(idx)
        ch_idx = idx;
        ch_label = labels(idx);
    end
end

function bin_vec = parse_eventlist_bins(filename)
    txt = fileread(filename);
    lines = regexp(txt, '\r\n|\n|\r', 'split');

    bin_vec = [];

    for ii = 1:numel(lines)
        line = strtrim(lines{ii});

        if isempty(line) || startsWith(line, '#')
            continue;
        end
        if isempty(regexp(line, '^\d+', 'once'))
            continue;
        end

        tok_bin = regexp(line, '\[\s*(\d*)\s*\]\s*$', 'tokens', 'once');
        if isempty(tok_bin) || isempty(tok_bin{1})
            continue;
        end

        this_bin = str2double(tok_bin{1});
        if ~isnan(this_bin)
            bin_vec(end+1,1) = this_bin; %#ok<AGROW>
        end
    end
end

function plot_condition_scatter_with_mean_se_color(x1, x2, x3, labels, ttl, ylab, c1, c2, c3, save_file)
    fig = figure('Visible','off','Color','w'); hold on;
    X = {x1, x2, x3};
    C = {c1, c2, c3};

    for k = 1:3
        y = X{k};
        y = y(~isnan(y));
        if isempty(y)
            continue;
        end

        jitter = (rand(size(y)) - 0.5) * 0.18;
        scatter(k + jitter, y, 26, 'filled', 'MarkerFaceColor', C{k}, 'MarkerEdgeColor', C{k});

        mu = mean(y, 'omitnan');
        se = std(y, 'omitnan') / sqrt(sum(~isnan(y)));

        errorbar(k, mu, se, 'Color', C{k}, 'LineWidth', 1.8, 'CapSize', 10);
        scatter(k, mu, 70, 'd', 'filled', 'MarkerFaceColor', C{k}, 'MarkerEdgeColor', C{k});
    end

    xlim([0.5 3.5]);
    xticks(1:3);
    xticklabels(labels);
    ylabel(ylab);
    title(ttl, 'Interpreter', 'none');
    grid on;

    saveas(fig, save_file);
    close(fig);
end