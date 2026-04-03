%% Prediction阶段：7个电极分别分析，不合并
%% ERP差值 = 高金额(bin3) - 低金额(bin1)
%% ERP指标：
%%   1) 320-500ms 平均值
%%   2) 300-550ms 正峰 / 负峰 / 绝对峰
%% 行为指标：
%%   低F比例、低J比例、高F比例、高J比例、高减低F差、高减低J差
%% 相关：
%%   Pearson + Spearman
%% 被试：
%%   仅使用 prediction_erp_list.txt 中的被试
%% 输出：
%%   所有结果保存在同一个总文件夹里

clear; clc;

%% ========= 路径 =========
root_path = 'I:\output';
list_file = 'I:\output\prediction_erp_list.txt';
%% =======================

%% 参数
avg_win  = [320 500];
peak_win = [300 550];

% prediction bins
low_bin_prediction  = 1;   % 低金额
high_bin_prediction = 3;   % 高金额

% response bins
low_F_bin  = 1;  % 低正确 = F
low_J_bin  = 2;  % 低错误 = J
high_F_bin = 5;  % 高正确 = F
high_J_bin = 6;  % 高错误 = J

target_channels = {'Fz','FCz','Cz','CPz','Pz','POz','Oz'};

%% 环境检查
if exist('pop_loaderp', 'file') ~= 2
    error('没有找到 pop_loaderp。请先运行 eeglab，再运行本脚本。');
end

if ~exist(list_file, 'file')
    error('名单文件不存在：%s', list_file);
end

%% 统一输出文件夹
result_dir = fullfile(root_path, 'prediction_7channels_fullCorrelation_results');
if ~exist(result_dir, 'dir')
    mkdir(result_dir);
end

plot_dir = fullfile(result_dir, 'plots');
if ~exist(plot_dir, 'dir')
    mkdir(plot_dir);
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

%% 建立结果表字段
var_names = {'subject_id','erp_file', ...
    'low_F_count','low_J_count','high_F_count','high_J_count', ...
    'low_F_rate','low_J_rate','high_F_rate','high_J_rate', ...
    'diff_F_rate_high_minus_low','diff_J_rate_high_minus_low'};
var_types = {'string','string', ...
    'double','double','double','double', ...
    'double','double','double','double', ...
    'double','double'};

for c = 1:numel(target_channels)
    ch = target_channels{c};

    var_names{end+1} = [ch '_index'];                 var_types{end+1} = 'double';

    var_names{end+1} = [ch '_low_avg_320_500'];       var_types{end+1} = 'double';
    var_names{end+1} = [ch '_high_avg_320_500'];      var_types{end+1} = 'double';
    var_names{end+1} = [ch '_diff_avg_320_500'];      var_types{end+1} = 'double';

    var_names{end+1} = [ch '_low_pospeak_300_550'];   var_types{end+1} = 'double';
    var_names{end+1} = [ch '_high_pospeak_300_550'];  var_types{end+1} = 'double';
    var_names{end+1} = [ch '_diff_pospeak_300_550'];  var_types{end+1} = 'double';

    var_names{end+1} = [ch '_low_negpeak_300_550'];   var_types{end+1} = 'double';
    var_names{end+1} = [ch '_high_negpeak_300_550'];  var_types{end+1} = 'double';
    var_names{end+1} = [ch '_diff_negpeak_300_550'];  var_types{end+1} = 'double';

    var_names{end+1} = [ch '_low_abspeak_300_550'];   var_types{end+1} = 'double';
    var_names{end+1} = [ch '_high_abspeak_300_550'];  var_types{end+1} = 'double';
    var_names{end+1} = [ch '_diff_abspeak_300_550'];  var_types{end+1} = 'double';
end

results = table('Size', [n_subj, numel(var_names)], ...
    'VariableTypes', var_types, ...
    'VariableNames', var_names);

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

    avg_idx = find(ERP.times >= avg_win(1) & ERP.times <= avg_win(2));
    peak_idx = find(ERP.times >= peak_win(1) & ERP.times <= peak_win(2));

    if isempty(avg_idx)
        warning('%s 的ERP里没有平均值时间窗 [%d %d] ms。', subj_id, avg_win(1), avg_win(2));
        continue;
    end
    if isempty(peak_idx)
        warning('%s 的ERP里没有峰值时间窗 [%d %d] ms。', subj_id, peak_win(1), peak_win(2));
        continue;
    end

    %% 读取行为
    resp_file = fullfile(subj_path, 'response_eventlist.txt');

    low_F_count  = NaN; low_J_count  = NaN;
    high_F_count = NaN; high_J_count = NaN;
    low_F_rate   = NaN; low_J_rate   = NaN;
    high_F_rate  = NaN; high_J_rate  = NaN;
    diff_F_rate  = NaN; diff_J_rate  = NaN;

    if exist(resp_file, 'file')
        try
            bin_vec = parse_eventlist_bins(resp_file);

            low_F_count  = sum(bin_vec == low_F_bin);
            low_J_count  = sum(bin_vec == low_J_bin);
            high_F_count = sum(bin_vec == high_F_bin);
            high_J_count = sum(bin_vec == high_J_bin);

            low_total  = low_F_count + low_J_count;
            high_total = high_F_count + high_J_count;

            if low_total > 0
                low_F_rate = low_F_count / low_total * 100;
                low_J_rate = low_J_count / low_total * 100;
            end
            if high_total > 0
                high_F_rate = high_F_count / high_total * 100;
                high_J_rate = high_J_count / high_total * 100;
            end

            if ~isnan(high_F_rate) && ~isnan(low_F_rate)
                diff_F_rate = high_F_rate - low_F_rate;
            end
            if ~isnan(high_J_rate) && ~isnan(low_J_rate)
                diff_J_rate = high_J_rate - low_J_rate;
            end

        catch ME
            warning('%s 的 response_eventlist.txt 解析失败：%s', subj_id, ME.message);
        end
    else
        warning('%s 缺少 response_eventlist.txt', subj_id);
    end

    %% 保存行为
    results.subject_id(i) = subj_id;
    results.erp_file(i) = string(erp_file);

    results.low_F_count(i)  = low_F_count;
    results.low_J_count(i)  = low_J_count;
    results.high_F_count(i) = high_F_count;
    results.high_J_count(i) = high_J_count;

    results.low_F_rate(i)   = low_F_rate;
    results.low_J_rate(i)   = low_J_rate;
    results.high_F_rate(i)  = high_F_rate;
    results.high_J_rate(i)  = high_J_rate;

    results.diff_F_rate_high_minus_low(i) = diff_F_rate;
    results.diff_J_rate_high_minus_low(i) = diff_J_rate;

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
            low_avg_wave   = squeeze(ERP.bindata(ch_idx, avg_idx,  low_bin_prediction));
            high_avg_wave  = squeeze(ERP.bindata(ch_idx, avg_idx, high_bin_prediction));
            low_peak_wave  = squeeze(ERP.bindata(ch_idx, peak_idx,  low_bin_prediction));
            high_peak_wave = squeeze(ERP.bindata(ch_idx, peak_idx, high_bin_prediction));
        catch
            warning('%s 的 %s 通道提取失败。', subj_id, ch);
            continue;
        end

        % 平均值
        low_avg  = mean(low_avg_wave,  'omitnan');
        high_avg = mean(high_avg_wave, 'omitnan');
        diff_avg = high_avg - low_avg;

        % 正峰
        low_pos  = max(low_peak_wave);
        high_pos = max(high_peak_wave);
        diff_pos = high_pos - low_pos;

        % 负峰
        low_neg  = min(low_peak_wave);
        high_neg = min(high_peak_wave);
        diff_neg = high_neg - low_neg;

        % 绝对峰（保留正负号）
        [~, idx_low_abs]  = max(abs(low_peak_wave));
        [~, idx_high_abs] = max(abs(high_peak_wave));
        low_abs  = low_peak_wave(idx_low_abs);
        high_abs = high_peak_wave(idx_high_abs);
        diff_abs = high_abs - low_abs;

        results{i, [ch '_low_avg_320_500']}      = low_avg;
        results{i, [ch '_high_avg_320_500']}     = high_avg;
        results{i, [ch '_diff_avg_320_500']}     = diff_avg;

        results{i, [ch '_low_pospeak_300_550']}  = low_pos;
        results{i, [ch '_high_pospeak_300_550']} = high_pos;
        results{i, [ch '_diff_pospeak_300_550']} = diff_pos;

        results{i, [ch '_low_negpeak_300_550']}  = low_neg;
        results{i, [ch '_high_negpeak_300_550']} = high_neg;
        results{i, [ch '_diff_negpeak_300_550']} = diff_neg;

        results{i, [ch '_low_abspeak_300_550']}  = low_abs;
        results{i, [ch '_high_abspeak_300_550']} = high_abs;
        results{i, [ch '_diff_abspeak_300_550']} = diff_abs;

        fprintf('%s | %s(%d) | Avg差=%.3f | Pos差=%.3f | Neg差=%.3f | Abs差=%.3f\n', ...
            subj_id, ch_label, ch_idx, diff_avg, diff_pos, diff_neg, diff_abs);
    end

    fprintf('%s | 低F=%.2f%% | 低J=%.2f%% | 高F=%.2f%% | 高J=%.2f%% | F差=%.2f | J差=%.2f\n\n', ...
        subj_id, low_F_rate, low_J_rate, high_F_rate, high_J_rate, diff_F_rate, diff_J_rate);
end

%% 删除空行
valid_subject = results.subject_id ~= "";
results = results(valid_subject, :);

fprintf('最终被试级结果人数：%d\n', height(results));

%% 保存被试级结果
subject_level_file = fullfile(result_dir, 'subject_level_results.xlsx');
writetable(results, subject_level_file, 'Sheet', 'subject_level');

%% 相关汇总
behavior_vars = { ...
    'low_F_rate', 'Low_F_rate'; ...
    'low_J_rate', 'Low_J_rate'; ...
    'high_F_rate', 'High_F_rate'; ...
    'high_J_rate', 'High_J_rate'; ...
    'diff_F_rate_high_minus_low', 'HighMinusLow_F_rate'; ...
    'diff_J_rate_high_minus_low', 'HighMinusLow_J_rate'};

erp_metric_vars = {};
for c = 1:numel(target_channels)
    ch = target_channels{c};
    erp_metric_vars(end+1,:) = {ch, [ch '_diff_avg_320_500'],     'Average_320_500'}; %#ok<AGROW>
    erp_metric_vars(end+1,:) = {ch, [ch '_diff_pospeak_300_550'], 'PositivePeak_300_550'}; %#ok<AGROW>
    erp_metric_vars(end+1,:) = {ch, [ch '_diff_negpeak_300_550'], 'NegativePeak_300_550'}; %#ok<AGROW>
    erp_metric_vars(end+1,:) = {ch, [ch '_diff_abspeak_300_550'], 'AbsolutePeak_300_550'}; %#ok<AGROW>
end

summary_rows = {};

for e = 1:size(erp_metric_vars,1)
    ch = erp_metric_vars{e,1};
    erp_var = erp_metric_vars{e,2};
    erp_metric_name = erp_metric_vars{e,3};

    x = results.(erp_var);

    for b = 1:size(behavior_vars,1)
        beh_var = behavior_vars{b,1};
        beh_name = behavior_vars{b,2};
        y = results.(beh_var);

        valid = ~isnan(x) & ~isnan(y);
        n = sum(valid);

        % Pearson
        r_pearson = NaN; p_pearson = NaN;
        if n >= 3
            [r_pearson, p_pearson] = corr(x(valid), y(valid), 'type', 'Pearson', 'rows', 'complete');
        end

        % Spearman
        r_spearman = NaN; p_spearman = NaN;
        if n >= 3
            [r_spearman, p_spearman] = corr(x(valid), y(valid), 'type', 'Spearman', 'rows', 'complete');
        end

        summary_rows(end+1,:) = { ...
            ch, erp_metric_name, erp_var, ...
            beh_name, beh_var, ...
            n, ...
            r_pearson, p_pearson, ...
            r_spearman, p_spearman}; %#ok<AGROW>
    end
end

summary_tbl = cell2table(summary_rows, ...
    'VariableNames', {'Channel','ERP_Metric','ERP_VarName', ...
                      'Behavior_Metric','Behavior_VarName', ...
                      'n', ...
                      'Pearson_r','Pearson_p', ...
                      'Spearman_r','Spearman_p'});

summary_file = fullfile(result_dir, 'correlation_summary.xlsx');
writetable(summary_tbl, summary_file, 'Sheet', 'correlation_summary');

% 再保存按 Pearson p 排序版本
[~, idx_sort_p] = sort(summary_tbl.Pearson_p);
summary_sorted_pearson = summary_tbl(idx_sort_p,:);
writetable(summary_sorted_pearson, summary_file, 'Sheet', 'sorted_by_Pearson_p');

% 再保存按 Spearman p 排序版本
[~, idx_sort_s] = sort(summary_tbl.Spearman_p);
summary_sorted_spearman = summary_tbl(idx_sort_s,:);
writetable(summary_sorted_spearman, summary_file, 'Sheet', 'sorted_by_Spearman_p');

%% 画散点图
for k = 1:height(summary_tbl)
    ch = summary_tbl.Channel{k};
    erp_metric_name = summary_tbl.ERP_Metric{k};
    erp_var = summary_tbl.ERP_VarName{k};
    beh_name = summary_tbl.Behavior_Metric{k};
    beh_var = summary_tbl.Behavior_VarName{k};

    x = results.(erp_var);
    y = results.(beh_var);
    valid = ~isnan(x) & ~isnan(y);

    if sum(valid) < 3
        continue;
    end

    % Pearson 图
    r = summary_tbl.Pearson_r(k);
    p = summary_tbl.Pearson_p(k);
    n = summary_tbl.n(k);

    fig1 = figure('Visible','off','Color','w');
    scatter(x(valid), y(valid), 40, 'filled');
    xlabel(sprintf('%s | %s | High-Low', ch, erp_metric_name), 'Interpreter', 'none');
    ylabel(strrep(beh_name, '_', ' '), 'Interpreter', 'none');
    title(sprintf('Pearson | %s | %s | r=%.4f p=%.4f n=%d', ch, beh_name, r, p, n), 'Interpreter', 'none');
    grid on;

    file1 = fullfile(plot_dir, sprintf('Pearson__%s__%s__vs__%s.png', ch, erp_metric_name, beh_name));
    saveas(fig1, file1);
    close(fig1);

    % Spearman 图
    r2 = summary_tbl.Spearman_r(k);
    p2 = summary_tbl.Spearman_p(k);

    fig2 = figure('Visible','off','Color','w');
    scatter(x(valid), y(valid), 40, 'filled');
    xlabel(sprintf('%s | %s | High-Low', ch, erp_metric_name), 'Interpreter', 'none');
    ylabel(strrep(beh_name, '_', ' '), 'Interpreter', 'none');
    title(sprintf('Spearman | %s | %s | r=%.4f p=%.4f n=%d', ch, beh_name, r2, p2, n), 'Interpreter', 'none');
    grid on;

    file2 = fullfile(plot_dir, sprintf('Spearman__%s__%s__vs__%s.png', ch, erp_metric_name, beh_name));
    saveas(fig2, file2);
    close(fig2);
end

%% 保存文字总结
txt_file = fullfile(result_dir, 'README_results.txt');
fid = fopen(txt_file, 'w', 'n', 'UTF-8');
if fid ~= -1
    fprintf(fid, 'Prediction 7-channel full correlation analysis\n\n');
    fprintf(fid, '被试名单文件：%s\n', list_file);
    fprintf(fid, '结果总文件夹：%s\n\n', result_dir);

    fprintf(fid, 'ERP阶段：Prediction\n');
    fprintf(fid, 'ERP差值：高金额(bin3) - 低金额(bin1)\n');
    fprintf(fid, '平均值时间窗：320-500 ms\n');
    fprintf(fid, '峰值时间窗：300-550 ms\n');
    fprintf(fid, '峰值类型：正峰 / 负峰 / 绝对峰\n');
    fprintf(fid, '电极：Fz, FCz, Cz, CPz, Pz, POz, Oz（分别分析，不合并）\n\n');

    fprintf(fid, '行为来自 response_eventlist.txt：\n');
    fprintf(fid, '低F=bin1, 低J=bin2, 高F=bin5, 高J=bin6\n');
    fprintf(fid, '行为指标：低F比例、低J比例、高F比例、高J比例、高减低F差、高减低J差\n\n');

    fprintf(fid, '输出文件：\n');
    fprintf(fid, '1) 被试级结果：%s\n', subject_level_file);
    fprintf(fid, '2) 相关汇总：%s\n', summary_file);
    fprintf(fid, '3) 散点图文件夹：%s\n', plot_dir);
    fprintf(fid, '4) 本说明：%s\n\n', txt_file);

    fprintf(fid, '相关汇总表中每一行都包含：\n');
    fprintf(fid, '电极、ERP指标、行为指标、n、Pearson r/p、Spearman r/p\n');
    fclose(fid);
end

fprintf('\n全部完成。\n');
fprintf('结果总文件夹：%s\n', result_dir);
fprintf('被试级结果：%s\n', subject_level_file);
fprintf('相关汇总：%s\n', summary_file);
fprintf('散点图文件夹：%s\n', plot_dir);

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

        if isempty(line)
            continue;
        end
        if startsWith(line, '#')
            continue;
        end
        if isempty(regexp(line, '^\d+', 'once'))
            continue;
        end

        tok_bin = regexp(line, '\[\s*(\d*)\s*\]\s*$', 'tokens', 'once');
        if isempty(tok_bin)
            continue;
        end
        if isempty(tok_bin{1})
            continue;
        end

        this_bin = str2double(tok_bin{1});
        if ~isnan(this_bin)
            bin_vec(end+1,1) = this_bin; %#ok<AGROW>
        end
    end
end