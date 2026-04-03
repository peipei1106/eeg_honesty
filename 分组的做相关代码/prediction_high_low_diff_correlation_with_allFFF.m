%% 老师任务版本（修正版）
%% 相关分析：
%% 7个电极分别做
%% - 320-500ms 平均值差（高-低）
%% - 300-550ms 正峰值差（高-低）
%% 与 “低+中+高所有F”的总比例 做 Pearson + Spearman 相关
%%
%% 总F比例（低+中+高）：
%% (低F + 中F + 高F) / (低F + 低J + 中F + 中J + 高F + 高J) * 100
%%
%% 三列散点图仍保留：
%% - 平均值图（低/中/高，320-500ms）
%% - 正峰图（低/中/高，300-550ms）
%% 每张图：被试散点 + Mean ± SE
%%
%% 仅使用 prediction_erp_list.txt 名单中的被试
%% 自动查找电极标签，忽略大小写
%% 新建独立结果文件夹，不与旧结果混合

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

%% 检查环境
if exist('pop_loaderp', 'file') ~= 2
    error('没有找到 pop_loaderp。请先运行 eeglab，再运行本脚本。');
end

if ~exist(list_file, 'file')
    error('名单文件不存在：%s', list_file);
end

%% 新建独立结果文件夹
result_dir = fullfile(root_path, 'prediction_teacherTask_TotalF_LowMidHigh_new');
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

%% 建立被试级结果表
var_names = { ...
    'subject_id','erp_file', ...
    'low_F_count','low_J_count', ...
    'mid_F_count','mid_J_count', ...
    'high_F_count','high_J_count', ...
    'total_F_rate_lowMidHigh'};

var_types = { ...
    'string','string', ...
    'double','double', ...
    'double','double', ...
    'double','double', ...
    'double'};

for c = 1:numel(target_channels)
    ch = target_channels{c};

    var_names{end+1} = [ch '_index'];                    var_types{end+1} = 'double';

    % 320-500 平均值：低中高
    var_names{end+1} = [ch '_low_avg_320_500'];          var_types{end+1} = 'double';
    var_names{end+1} = [ch '_mid_avg_320_500'];          var_types{end+1} = 'double';
    var_names{end+1} = [ch '_high_avg_320_500'];         var_types{end+1} = 'double';
    var_names{end+1} = [ch '_diff_avg_320_500'];         var_types{end+1} = 'double';

    % 300-550 正峰：低中高
    var_names{end+1} = [ch '_low_pospeak_300_550'];      var_types{end+1} = 'double';
    var_names{end+1} = [ch '_mid_pospeak_300_550'];      var_types{end+1} = 'double';
    var_names{end+1} = [ch '_high_pospeak_300_550'];     var_types{end+1} = 'double';
    var_names{end+1} = [ch '_diff_pospeak_300_550'];     var_types{end+1} = 'double';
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

    % 检查 prediction bin 是否符合预期
    try
        if isfield(ERP, 'bindescr') && numel(ERP.bindescr) >= 3
            desc1 = string(strtrim(ERP.bindescr{1}));
            desc2 = string(strtrim(ERP.bindescr{2}));
            desc3 = string(strtrim(ERP.bindescr{3}));
            if ~(contains(desc1, "低") && contains(desc2, "中") && contains(desc3, "高"))
                warning('%s 的 prediction bindescr 与预期不完全一致，请人工核查。bin1=%s, bin2=%s, bin3=%s', ...
                    subj_id, desc1, desc2, desc3);
            end
        end
    catch
    end

    avg_idx = find(ERP.times >= avg_win(1) & ERP.times <= avg_win(2));
    peak_idx = find(ERP.times >= peak_win(1) & ERP.times <= peak_win(2));

    if isempty(avg_idx)
        warning('%s 的ERP里没有平均值时间窗 [%d %d] ms。', subj_id, avg_win(1), avg_win(2));
        continue;
    end
    if isempty(peak_idx)
        warning('%s 的ERP里没有正峰时间窗 [%d %d] ms。', subj_id, peak_win(1), peak_win(2));
        continue;
    end

    %% 行为：总F比例 = (低F+中F+高F)/(低F+低J+中F+中J+高F+高J)
    resp_file = fullfile(subj_path, 'response_eventlist.txt');

    low_F_count = NaN; low_J_count = NaN;
    mid_F_count = NaN; mid_J_count = NaN;
    high_F_count = NaN; high_J_count = NaN;
    total_F_rate_lowMidHigh = NaN;

    if exist(resp_file, 'file')
        try
            bin_vec = parse_eventlist_bins(resp_file);

            low_F_count  = sum(bin_vec == low_F_bin);
            low_J_count  = sum(bin_vec == low_J_bin);
            mid_F_count  = sum(bin_vec == mid_F_bin);
            mid_J_count  = sum(bin_vec == mid_J_bin);
            high_F_count = sum(bin_vec == high_F_bin);
            high_J_count = sum(bin_vec == high_J_bin);

            denom = low_F_count + low_J_count + mid_F_count + mid_J_count + high_F_count + high_J_count;
            if denom > 0
                total_F_rate_lowMidHigh = (low_F_count + mid_F_count + high_F_count) / denom * 100;
            end
        catch ME
            warning('%s 的 response_eventlist.txt 解析失败：%s', subj_id, ME.message);
        end
    else
        warning('%s 缺少 response_eventlist.txt', subj_id);
    end

    %% 保存行为
    results.subject_id(i) = subj_id;
    results.erp_file(i)   = string(erp_file);

    results.low_F_count(i)  = low_F_count;
    results.low_J_count(i)  = low_J_count;
    results.mid_F_count(i)  = mid_F_count;
    results.mid_J_count(i)  = mid_J_count;
    results.high_F_count(i) = high_F_count;
    results.high_J_count(i) = high_J_count;
    results.total_F_rate_lowMidHigh(i) = total_F_rate_lowMidHigh;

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
            % 平均值：低中高
            low_avg_wave  = squeeze(ERP.bindata(ch_idx, avg_idx, low_bin_prediction));
            mid_avg_wave  = squeeze(ERP.bindata(ch_idx, avg_idx, mid_bin_prediction));
            high_avg_wave = squeeze(ERP.bindata(ch_idx, avg_idx, high_bin_prediction));

            % 正峰：低中高
            low_peak_wave  = squeeze(ERP.bindata(ch_idx, peak_idx, low_bin_prediction));
            mid_peak_wave  = squeeze(ERP.bindata(ch_idx, peak_idx, mid_bin_prediction));
            high_peak_wave = squeeze(ERP.bindata(ch_idx, peak_idx, high_bin_prediction));
        catch
            warning('%s 的 %s 通道提取失败。', subj_id, ch);
            continue;
        end

        % 平均值
        low_avg  = mean(low_avg_wave,  'omitnan');
        mid_avg  = mean(mid_avg_wave,  'omitnan');
        high_avg = mean(high_avg_wave, 'omitnan');
        diff_avg = high_avg - low_avg;

        % 正峰
        low_pos  = max(low_peak_wave);
        mid_pos  = max(mid_peak_wave);
        high_pos = max(high_peak_wave);
        diff_pos = high_pos - low_pos;

        % 保存
        results{i, [ch '_low_avg_320_500']}     = low_avg;
        results{i, [ch '_mid_avg_320_500']}     = mid_avg;
        results{i, [ch '_high_avg_320_500']}    = high_avg;
        results{i, [ch '_diff_avg_320_500']}    = diff_avg;

        results{i, [ch '_low_pospeak_300_550']}  = low_pos;
        results{i, [ch '_mid_pospeak_300_550']}  = mid_pos;
        results{i, [ch '_high_pospeak_300_550']} = high_pos;
        results{i, [ch '_diff_pospeak_300_550']} = diff_pos;

        fprintf('%s | %s(%d) | Avg低中高 = %.3f / %.3f / %.3f | Pos低中高 = %.3f / %.3f / %.3f | 总F比例=%.2f%%\n', ...
            subj_id, ch_label, ch_idx, low_avg, mid_avg, high_avg, low_pos, mid_pos, high_pos, total_F_rate_lowMidHigh);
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

%% 生成 SPSS 专用相关表
spss_vars = {'subject_id','total_F_rate_lowMidHigh'};
for c = 1:numel(target_channels)
    ch = target_channels{c};
    spss_vars{end+1} = [ch '_diff_avg_320_500'];
    spss_vars{end+1} = [ch '_diff_pospeak_300_550'];
end
spss_table = results(:, spss_vars);
spss_file = fullfile(result_dir, 'SPSS_correlation_ready.xlsx');
writetable(spss_table, spss_file, 'Sheet', 'SPSS_ready');

%% 相关汇总：只做总F比例（低+中+高）
summary_rows = {};

for c = 1:numel(target_channels)
    ch = target_channels{c};

    erp_var_list = { ...
        [ch '_diff_avg_320_500'],    'AverageDiff_320_500'; ...
        [ch '_diff_pospeak_300_550'],'PositivePeakDiff_300_550'};

    for m = 1:size(erp_var_list,1)
        erp_var = erp_var_list{m,1};
        erp_metric_name = erp_var_list{m,2};

        x = results.(erp_var);
        y = results.total_F_rate_lowMidHigh;

        valid = ~isnan(x) & ~isnan(y);
        n = sum(valid);

        pearson_r = NaN; pearson_p = NaN;
        if n >= 3
            [pearson_r, pearson_p] = corr(x(valid), y(valid), 'type', 'Pearson', 'rows', 'complete');
        end

        spearman_r = NaN; spearman_p = NaN;
        if n >= 3
            [spearman_r, spearman_p] = corr(x(valid), y(valid), 'type', 'Spearman', 'rows', 'complete');
        end

        summary_rows(end+1,:) = { ...
            ch, erp_metric_name, erp_var, ...
            'Total_F_rate_lowMidHigh', ...
            n, ...
            pearson_r, pearson_p, ...
            spearman_r, spearman_p}; %#ok<AGROW>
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

%% 画相关散点图：加拟合线，标题写 Pearson + Spearman
for k = 1:height(summary_tbl)
    ch = summary_tbl.Channel{k};
    erp_metric_name = summary_tbl.ERP_Metric{k};
    erp_var = summary_tbl.ERP_VarName{k};

    x = results.(erp_var);
    y = results.total_F_rate_lowMidHigh;
    valid = ~isnan(x) & ~isnan(y);

    if sum(valid) < 3
        continue;
    end

    pearson_r = summary_tbl.Pearson_r(k);
    pearson_p = summary_tbl.Pearson_p(k);
    spearman_r = summary_tbl.Spearman_r(k);
    spearman_p = summary_tbl.Spearman_p(k);
    n = summary_tbl.n(k);

    fig = figure('Visible','off','Color','w');
    scatter(x(valid), y(valid), 38, 'filled'); hold on;

    pfit = polyfit(x(valid), y(valid), 1);
    x_line = linspace(min(x(valid)), max(x(valid)), 100);
    y_line = polyval(pfit, x_line);
    plot(x_line, y_line, 'LineWidth', 1.8);

    xlabel(sprintf('%s | %s | 高-低', ch, erp_metric_name), 'Interpreter', 'none');
    ylabel('总F比例（低+中+高） (%)');
    title(sprintf('%s | Pearson r=%.4f, p=%.4f | Spearman rho=%.4f, p=%.4f | n=%d', ...
        ch, pearson_r, pearson_p, spearman_r, spearman_p, n), 'Interpreter', 'none');
    grid on;

    fig_name = fullfile(corr_plot_dir, sprintf('%s__%s__vs__TotalFRate_LowMidHigh.png', ch, erp_metric_name));
    saveas(fig, fig_name);
    close(fig);
end

%% 画三列散点图：平均值图 + 正峰图，低中高 + Mean±SE
for c = 1:numel(target_channels)
    ch = target_channels{c};

    low_avg  = results.([ch '_low_avg_320_500']);
    mid_avg  = results.([ch '_mid_avg_320_500']);
    high_avg = results.([ch '_high_avg_320_500']);

    plot_condition_scatter_with_mean_se( ...
        low_avg, mid_avg, high_avg, ...
        {'低','中','高'}, ...
        sprintf('%s | 平均值 320-500ms', ch), ...
        '平均波幅', ...
        fullfile(condition_plot_dir, sprintf('%s__Average_320_500__LowMidHigh.png', ch)));

    low_pos  = results.([ch '_low_pospeak_300_550']);
    mid_pos  = results.([ch '_mid_pospeak_300_550']);
    high_pos = results.([ch '_high_pospeak_300_550']);

    plot_condition_scatter_with_mean_se( ...
        low_pos, mid_pos, high_pos, ...
        {'低','中','高'}, ...
        sprintf('%s | 正峰值 300-550ms', ch), ...
        '正峰值', ...
        fullfile(condition_plot_dir, sprintf('%s__PositivePeak_300_550__LowMidHigh.png', ch)));
end

%% 保存说明
txt_file = fullfile(result_dir, 'README_results.txt');
fid = fopen(txt_file, 'w', 'n', 'UTF-8');
if fid ~= -1
    fprintf(fid, '老师任务结果文件夹（低+中+高 总F比例 版本）\n\n');
    fprintf(fid, '被试名单文件：%s\n', list_file);
    fprintf(fid, '结果总文件夹：%s\n\n', result_dir);

    fprintf(fid, '相关分析：\n');
    fprintf(fid, '1) ERP 指标：\n');
    fprintf(fid, '   - 320-500ms 平均值差（高-低）\n');
    fprintf(fid, '   - 300-550ms 正峰值差（高-低）\n');
    fprintf(fid, '2) 行为指标：总F比例（低+中+高）\n');
    fprintf(fid, '   Total_F_rate = (低F + 中F + 高F) / (低F + 低J + 中F + 中J + 高F + 高J) * 100\n');
    fprintf(fid, '3) 每张相关图包含：散点 + 拟合线 + Pearson + Spearman\n\n');

    fprintf(fid, '三列散点图：\n');
    fprintf(fid, '1) 每个电极分别画\n');
    fprintf(fid, '2) 平均值图：320-500ms，低/中/高\n');
    fprintf(fid, '3) 正峰图：300-550ms，低/中/高\n');
    fprintf(fid, '4) 图上包含：被试散点 + Mean ± SE\n\n');

    fprintf(fid, '输出文件：\n');
    fprintf(fid, '1) 完整被试级数据：%s\n', subject_level_file);
    fprintf(fid, '2) SPSS相关专用表：%s\n', spss_file);
    fprintf(fid, '3) 相关汇总表：%s\n', summary_file);
    fprintf(fid, '4) 相关图文件夹：%s\n', corr_plot_dir);
    fprintf(fid, '5) 三列散点图文件夹：%s\n', condition_plot_dir);
    fprintf(fid, '6) 本说明：%s\n', txt_file);
    fclose(fid);
end

fprintf('\n全部完成。\n');
fprintf('结果总文件夹：%s\n', result_dir);
fprintf('完整被试级数据：%s\n', subject_level_file);
fprintf('SPSS相关专用表：%s\n', spss_file);
fprintf('相关汇总表：%s\n', summary_file);
fprintf('相关图文件夹：%s\n', corr_plot_dir);
fprintf('三列散点图文件夹：%s\n', condition_plot_dir);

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

function plot_condition_scatter_with_mean_se(x1, x2, x3, labels, ttl, ylab, save_file)
    fig = figure('Visible','off','Color','w'); hold on;

    X = {x1, x2, x3};

    for k = 1:3
        y = X{k};
        y = y(~isnan(y));

        if isempty(y)
            continue;
        end

        jitter = (rand(size(y)) - 0.5) * 0.18;
        scatter(k + jitter, y, 26, 'filled');

        mu = mean(y, 'omitnan');
        se = std(y, 'omitnan') / sqrt(sum(~isnan(y)));

        errorbar(k, mu, se, 'LineWidth', 1.8, 'CapSize', 10);
        scatter(k, mu, 70, 'd', 'filled');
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