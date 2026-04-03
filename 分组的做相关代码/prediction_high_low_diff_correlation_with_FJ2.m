%% 仅使用 prediction_erp_list.txt 名单中的被试
%% 自动寻找每个被试的 PZ 通道
%% Prediction阶段 PZ 320-500ms 高金额-低金额，与高金额J比例做相关

clear; clc;

%% ========= 只改这里 =========
root_path = 'I:\output';  
list_file = 'I:\output\prediction_erp_list.txt';
%% ===========================

time_win = [320 500];

% prediction bins
low_bin_prediction  = 1;   % 低金额
high_bin_prediction = 3;   % 高金额

% response_eventlist bins
high_correct_bin_response = 5; % 高正确 = F
high_error_bin_response   = 6; % 高错误 = J

%% 检查环境
if exist('pop_loaderp', 'file') ~= 2
    error('没有找到 pop_loaderp。请先运行 eeglab，再运行本脚本。');
end

if ~exist(list_file, 'file')
    error('名单文件不存在：%s', list_file);
end

%% 读取名单文件
fid = fopen(list_file, 'r');
if fid == -1
    error('无法打开名单文件：%s', list_file);
end

raw_lines = textscan(fid, '%s', 'Delimiter', '\n', 'Whitespace', '');
fclose(fid);
raw_lines = raw_lines{1};
raw_lines = raw_lines(~cellfun(@isempty, strtrim(raw_lines)));

if isempty(raw_lines)
    error('名单文件是空的：%s', list_file);
end

n_subj = numel(raw_lines);

%% 结果表
results = table( ...
    strings(n_subj,1), ...
    strings(n_subj,1), ...
    nan(n_subj,1), ...
    strings(n_subj,1), ...
    nan(n_subj,1), ...
    nan(n_subj,1), ...
    nan(n_subj,1), ...
    nan(n_subj,1), ...
    nan(n_subj,1), ...
    nan(n_subj,1), ...
    'VariableNames', { ...
    'subject_id', ...
    'erp_file', ...
    'PZ_index', ...
    'PZ_label', ...
    'PZ_low_320_500', ...
    'PZ_high_320_500', ...
    'PZ_high_minus_low', ...
    'high_F_count', ...
    'high_J_count', ...
    'high_J_rate'});

fprintf('名单内被试数：%d\n\n', n_subj);

%% 主循环
for i = 1:n_subj
    erp_file = strtrim(raw_lines{i});

    [subj_path, erp_name, ext] = fileparts(erp_file);
    if ~strcmpi(ext, '.erp')
        warning('第%d行不是erp文件，跳过：%s', i, erp_file);
        continue;
    end

    token = regexp(erp_name, '^(s\d+)_prediction$', 'tokens', 'once');
    if isempty(token)
        warning('无法从文件名识别被试ID，跳过：%s', erp_file);
        continue;
    end
    subj_id = string(token{1});

    fprintf('======== 正在处理 %s ========\n', subj_id);

    %% 1) 读取 prediction ERP
    if ~exist(erp_file, 'file')
        warning('%s 的ERP文件不存在：%s', subj_id, erp_file);
        continue;
    end

    try
        ERP = pop_loaderp('filename', erp_file);
    catch ME
        warning('%s 的 prediction ERP 读取失败：%s', subj_id, ME.message);
        continue;
    end

    %% 2) 自动找 PZ
    [pz_idx, pz_label] = find_pz_channel(ERP);

    if isnan(pz_idx)
        warning('%s 找不到 PZ 通道，跳过。', subj_id);
        continue;
    end

    % 检查时间窗
    time_idx = find(ERP.times >= time_win(1) & ERP.times <= time_win(2));
    if isempty(time_idx)
        warning('%s 的ERP里没有 [%d %d] ms 时间窗。', subj_id, time_win(1), time_win(2));
        continue;
    end

    % 提取PZ低/高金额平均波幅
    try
        low_data  = squeeze(ERP.bindata(pz_idx, time_idx, low_bin_prediction));
        high_data = squeeze(ERP.bindata(pz_idx, time_idx, high_bin_prediction));
    catch
        warning('%s 的 prediction bin 提取失败。', subj_id);
        continue;
    end

    PZ_low  = mean(low_data,  'omitnan');
    PZ_high = mean(high_data, 'omitnan');
    PZ_diff = PZ_high - PZ_low;

    %% 3) 读取 response_eventlist.txt
    resp_file = fullfile(subj_path, 'response_eventlist.txt');
    if ~exist(resp_file, 'file')
        warning('%s 缺少 response_eventlist.txt', subj_id);

        results.subject_id(i)        = subj_id;
        results.erp_file(i)          = string(erp_file);
        results.PZ_index(i)          = pz_idx;
        results.PZ_label(i)          = string(pz_label);
        results.PZ_low_320_500(i)    = PZ_low;
        results.PZ_high_320_500(i)   = PZ_high;
        results.PZ_high_minus_low(i) = PZ_diff;
        continue;
    end

    try
        bin_vec = parse_eventlist_bins(resp_file);
    catch ME
        warning('%s 的 response_eventlist.txt 解析失败：%s', subj_id, ME.message);

        results.subject_id(i)        = subj_id;
        results.erp_file(i)          = string(erp_file);
        results.PZ_index(i)          = pz_idx;
        results.PZ_label(i)          = string(pz_label);
        results.PZ_low_320_500(i)    = PZ_low;
        results.PZ_high_320_500(i)   = PZ_high;
        results.PZ_high_minus_low(i) = PZ_diff;
        continue;
    end

    % 高金额：bin5=高正确(F), bin6=高错误(J)
    high_F_count = sum(bin_vec == high_correct_bin_response);
    high_J_count = sum(bin_vec == high_error_bin_response);
    high_total   = high_F_count + high_J_count;

    if high_total > 0
        high_J_rate = high_J_count / high_total * 100;
    else
        high_J_rate = NaN;
    end

    %% 4) 保存结果
    results.subject_id(i)        = subj_id;
    results.erp_file(i)          = string(erp_file);
    results.PZ_index(i)          = pz_idx;
    results.PZ_label(i)          = string(pz_label);
    results.PZ_low_320_500(i)    = PZ_low;
    results.PZ_high_320_500(i)   = PZ_high;
    results.PZ_high_minus_low(i) = PZ_diff;
    results.high_F_count(i)      = high_F_count;
    results.high_J_count(i)      = high_J_count;
    results.high_J_rate(i)       = high_J_rate;

    fprintf('%s | PZ=%s(%d) | PZ低=%.3f | PZ高=%.3f | 高-低=%.3f | 高F=%d | 高J=%d | 高J比例=%.2f%%\n\n', ...
        subj_id, pz_label, pz_idx, PZ_low, PZ_high, PZ_diff, high_F_count, high_J_count, high_J_rate);
end

%% 删除空行
valid_subject = results.subject_id ~= "";
results = results(valid_subject, :);

fprintf('最终成功纳入结果表的人数：%d\n', height(results));

%% 保存 Excel
excel_file = fullfile(root_path, 'prediction_onlyListed_autoFindPZ_PZ320_500_highMinusLow_vs_highJrate.xlsx');
writetable(results, excel_file);
fprintf('\nExcel已保存：\n%s\n', excel_file);

%% 做相关
valid_corr = ~isnan(results.PZ_high_minus_low) & ~isnan(results.high_J_rate);

if sum(valid_corr) >= 3
    [r,p] = corr(results.PZ_high_minus_low(valid_corr), results.high_J_rate(valid_corr), ...
        'type', 'Pearson', 'rows', 'complete');

    fprintf('\n相关结果：只保留名单中的被试，并自动寻找PZ\n');
    fprintf('r = %.4f, p = %.4f, n = %d\n', r, p, sum(valid_corr));

    fig = figure('Color', 'w');
    scatter(results.PZ_high_minus_low(valid_corr), results.high_J_rate(valid_corr), 40, 'filled');
    xlabel('Prediction PZ 320-500ms: 高金额 - 低金额');
    ylabel('高金额 J 键比例 (%)');
    title(sprintf('Auto-find PZ | r = %.4f, p = %.4f, n = %d', r, p, sum(valid_corr)));
    grid on;

    fig_file = fullfile(root_path, 'Corr_onlyListed_autoFindPZ_highMinusLow_vs_highJrate.png');
    saveas(fig, fig_file);
    fprintf('散点图已保存：\n%s\n', fig_file);
else
    fprintf('\n有效被试数不足，无法做相关。\n');
end

%% 保存 txt 总结
txt_file = fullfile(root_path, 'prediction_onlyListed_autoFindPZ_summary.txt');
fid = fopen(txt_file, 'w', 'n', 'UTF-8');
if fid ~= -1
    fprintf(fid, '仅使用 prediction_erp_list.txt 中被试\n');
    fprintf(fid, '自动寻找每个被试的 PZ 通道\n');
    fprintf(fid, 'Prediction阶段 PZ 320-500ms: 高金额 - 低金额，与高金额J比例相关\n\n');
    fprintf(fid, '名单文件：%s\n', list_file);
    fprintf(fid, '结果Excel：%s\n\n', excel_file);

    if exist('r', 'var')
        fprintf(fid, '相关结果：\n');
        fprintf(fid, 'r = %.6f\n', r);
        fprintf(fid, 'p = %.6f\n', p);
        fprintf(fid, 'n = %d\n\n', sum(valid_corr));
    else
        fprintf(fid, '相关未成功计算（有效被试数不足）。\n\n');
    end

    fprintf(fid, 'PZ通道索引已写入Excel中的 PZ_index 列。\n');
    fclose(fid);
end

fprintf('\n全部完成。\n');
fprintf('Excel：%s\n', excel_file);
fprintf('总结：%s\n', txt_file);

%% ===== 局部函数 =====
function [pz_idx, pz_label] = find_pz_channel(ERP)
    pz_idx = NaN;
    pz_label = "";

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

    % 优先精确匹配 PZ / Pz / pz
    idx = find(strcmpi(labels, 'PZ'), 1);

    % 如果没有，再尝试去空格后匹配
    if isempty(idx)
        labels2 = strip(labels);
        idx = find(strcmpi(labels2, 'PZ'), 1);
    end

    if ~isempty(idx)
        pz_idx = idx;
        pz_label = labels(idx);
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