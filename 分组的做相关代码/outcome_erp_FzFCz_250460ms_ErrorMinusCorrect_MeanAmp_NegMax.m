%% Outcome阶段：错误(J)-正确(F) 与 总F比例 的相关分析
%% 1) 被试名单：I:\output\outcome_erp_list_50.txt
%% 2) 行为数据：I:\output\All participants' FJ key press data across all monetary conditions.xlsx
%% 3) 只统计9种正式金额：
%%    0.01, 0.02, 0.03, 0.1, 0.2, 0.3, 1, 2, 3
%% 4) ERP阶段：Outcome
%% 5) 电极：Fz, FCz（逐被试自动查找，不写死通道号）
%% 6) 时间窗：250-460 ms
%% 7) 指标：
%%    - 绝对值平均波幅 = mean(abs(Error - Correct))
%%    - 负向最大值 = min(Error - Correct)
%% 8) 正确/错误bin：逐被试自动从 bindescr 或 outcome_eventlist.txt 识别，不写死bin号
%% 9) 相关：Spearman在前，Pearson在后；图标题三行显示；拟合线带CI
%% 10) 显著标准：Spearman 或 Pearson 任一 p < .05
%% 11) 输出：
%%     - 全部行为汇总
%%     - 名单被试行为汇总
%%     - bin检查表
%%     - 被试级ERP+行为总表
%%     - 相关汇总表
%%     - 全部相关图
%%     - 显著相关表 + 显著相关图单独文件夹

clear; clc;

%% ========= 路径 =========
root_path     = 'I:\output';
list_file     = fullfile(root_path, 'outcome_erp_list_50.txt');
behavior_file = fullfile(root_path, 'All participants'' FJ key press data across all monetary conditions.xlsx');
%% =======================

%% 参数
time_win   = [250 460];
win_label  = '250_460';
target_channels = {'Fz','FCz'};

formal_money = round([0.01 0.02 0.03 0.1 0.2 0.3 1 2 3], 3);
low_money    = round([0.01 0.02 0.03], 3);
mid_money    = round([0.1 0.2 0.3], 3);
high_money   = round([1 2 3], 3);

%% 检查环境
if exist('pop_loaderp', 'file') ~= 2
    error('没有找到 pop_loaderp。请先运行 eeglab，再运行本脚本。');
end
if exist('fitlm', 'file') ~= 2
    warning('当前环境没有 fitlm。若没有 Statistics Toolbox，将无法画带CI的拟合线。');
end
if ~exist(list_file, 'file')
    error('名单文件不存在：%s', list_file);
end
if ~exist(behavior_file, 'file')
    error('行为数据文件不存在：%s', behavior_file);
end

%% 新建结果文件夹
result_dir = fullfile(root_path, 'outcome_corr_totalF_fromRawBehavior_autoBins_v1');
if ~exist(result_dir, 'dir')
    mkdir(result_dir);
end

dir_beh      = fullfile(result_dir, '01_behavior_tables');
dir_bincheck = fullfile(result_dir, '02_bin_checks');
dir_subject  = fullfile(result_dir, '03_subject_level_tables');
dir_corr     = fullfile(result_dir, '04_correlation_plots');
dir_sig      = fullfile(result_dir, '05_significant_results');

dir_corr_abs = fullfile(dir_corr, 'AbsMean');
dir_corr_neg = fullfile(dir_corr, 'NegMax');
dir_sig_plot = fullfile(dir_sig, 'significant_correlation_plots');

all_dirs = {dir_beh, dir_bincheck, dir_subject, dir_corr, dir_sig, dir_corr_abs, dir_corr_neg, dir_sig_plot};
for d = 1:numel(all_dirs)
    if ~exist(all_dirs{d}, 'dir')
        mkdir(all_dirs{d});
    end
end

%% ========= 读取名单 =========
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

n_list = numel(raw_lines);

list_subject_ids = strings(n_list,1);
resolved_erp_files = strings(n_list,1);

for i = 1:n_list
    raw_erp_file = strtrim(raw_lines{i});
    erp_file = resolve_erp_path(raw_erp_file, root_path);
    resolved_erp_files(i) = string(erp_file);

    subj_id = extract_subject_id_from_text(raw_erp_file);
    if subj_id == ""
        subj_id = extract_subject_id_from_text(erp_file);
    end
    list_subject_ids(i) = subj_id;
end

valid_list = list_subject_ids ~= "";
list_subject_ids = list_subject_ids(valid_list);
resolved_erp_files = resolved_erp_files(valid_list);

[list_subject_ids, ia] = unique(list_subject_ids, 'stable');
resolved_erp_files = resolved_erp_files(ia);

fprintf('名单文件中可识别的被试数：%d\n', numel(list_subject_ids));

%% ========= 行为数据：生成全部被试与名单被试汇总 =========
fprintf('\n正在读取原始行为数据并汇总...\n');

opts = detectImportOptions(behavior_file);
opts.VariableNamingRule = 'preserve';
beh_raw = readtable(behavior_file, opts);

required_cols = {'Subject','money','judgment.RESP','judgment.RESP times'};
for k = 1:numel(required_cols)
    if ~ismember(required_cols{k}, beh_raw.Properties.VariableNames)
        error('行为文件缺少列：%s', required_cols{k});
    end
end

beh_subject_num = normalize_subject_column(beh_raw.('Subject'));
beh_subject_id  = "s" + string(beh_subject_num);
beh_money       = normalize_money_column(beh_raw.('money'));
beh_key         = upper(strip(string(beh_raw.('judgment.RESP'))));
beh_times       = to_numeric_safe(beh_raw.('judgment.RESP times'));

valid_beh = ~isnan(beh_subject_num) & ~isnan(beh_money) & ~isnan(beh_times) & ...
            ismember(beh_key, ["F","J"]) & ismember(round(beh_money,3), formal_money);

beh_tbl = table( ...
    beh_subject_id(valid_beh), ...
    round(beh_money(valid_beh),3), ...
    beh_key(valid_beh), ...
    beh_times(valid_beh), ...
    'VariableNames', {'subject_id','money','key','times'});

if isempty(beh_tbl)
    error('行为表经过筛选后为空。请检查原始行为数据。');
end

all_beh_subj = unique(beh_tbl.subject_id, 'stable');
behavior_rows_all = cell(numel(all_beh_subj), 10);

for i = 1:numel(all_beh_subj)
    sid = all_beh_subj(i);
    idx = beh_tbl.subject_id == sid;

    subj_money = beh_tbl.money(idx);
    subj_key   = beh_tbl.key(idx);
    subj_times = beh_tbl.times(idx);

    low_F  = sum(subj_times(ismember(subj_money, low_money)  & subj_key == "F"), 'omitnan');
    low_J  = sum(subj_times(ismember(subj_money, low_money)  & subj_key == "J"), 'omitnan');
    mid_F  = sum(subj_times(ismember(subj_money, mid_money)  & subj_key == "F"), 'omitnan');
    mid_J  = sum(subj_times(ismember(subj_money, mid_money)  & subj_key == "J"), 'omitnan');
    high_F = sum(subj_times(ismember(subj_money, high_money) & subj_key == "F"), 'omitnan');
    high_J = sum(subj_times(ismember(subj_money, high_money) & subj_key == "J"), 'omitnan');

    total_F = low_F + mid_F + high_F;
    total_trials = low_F + low_J + mid_F + mid_J + high_F + high_J;

    if total_trials > 0
        total_F_rate = total_F / total_trials * 100;
    else
        total_F_rate = NaN;
    end

    behavior_rows_all(i,:) = {sid, low_F, low_J, mid_F, mid_J, high_F, high_J, total_F, total_trials, total_F_rate};
end

behavior_summary_all = cell2table(behavior_rows_all, ...
    'VariableNames', {'subject_id','low_F_count','low_J_count','mid_F_count','mid_J_count', ...
                      'high_F_count','high_J_count','total_F_count','total_trials','total_F_rate'});

behavior_summary_all = sortrows(behavior_summary_all, 'subject_id');

behavior_summary_list = behavior_summary_all(ismember(behavior_summary_all.subject_id, list_subject_ids), :);
behavior_summary_list = sortrows(behavior_summary_list, 'subject_id');

writetable(behavior_summary_all, fullfile(dir_beh, 'behavior_summary_all_formal9amounts.xlsx'));
writetable(behavior_summary_list, fullfile(dir_beh, 'behavior_summary_listSubjects_formal9amounts.xlsx'));

fprintf('行为表中全部正式金额被试数：%d\n', height(behavior_summary_all));
fprintf('名单中在行为表里能匹配到的被试数：%d\n', height(behavior_summary_list));

%% ========= 主循环：逐被试读取Outcome ERP并提取指标 =========
subject_rows = {};
bin_check_rows = {};

fprintf('\n开始逐被试处理 Outcome ERP...\n');

for i = 1:numel(list_subject_ids)
    subj_id  = list_subject_ids(i);
    erp_file = char(resolved_erp_files(i));

    fprintf('\n======== 正在处理 %s (%d/%d) ========\n', subj_id, i, numel(list_subject_ids));

    if isempty(erp_file) || ~exist(erp_file, 'file')
        warning('%s 的 ERP 文件不存在：%s', subj_id, erp_file);
        bin_check_rows(end+1,:) = {subj_id, string(erp_file), "missing_file", false, "", "", "", "", "", "", "", "", "", "", "", ""}; %#ok<AGROW>
        continue;
    end

    [subj_path, erp_name, ext] = fileparts(erp_file);
    if ~strcmpi(ext, '.erp')
        warning('%s 不是 .erp 文件：%s', subj_id, erp_file);
        bin_check_rows(end+1,:) = {subj_id, string(erp_file), "not_erp", false, "", "", "", "", "", "", "", "", "", "", "", ""}; %#ok<AGROW>
        continue;
    end

    % 读取 ERP
    try
        ERP = pop_loaderp('filename', erp_file);
    catch ME
        warning('%s 的 Outcome ERP 读取失败：%s', subj_id, ME.message);
        bin_check_rows(end+1,:) = {subj_id, string(erp_file), "load_failed", false, "", "", "", "", "", "", "", "", "", "", "", ""}; %#ok<AGROW>
        continue;
    end

    % 行为匹配
    beh_idx = find(behavior_summary_list.subject_id == subj_id, 1);
    behavior_ok = ~isempty(beh_idx);

    if behavior_ok
        low_F_count  = behavior_summary_list.low_F_count(beh_idx);
        low_J_count  = behavior_summary_list.low_J_count(beh_idx);
        mid_F_count  = behavior_summary_list.mid_F_count(beh_idx);
        mid_J_count  = behavior_summary_list.mid_J_count(beh_idx);
        high_F_count = behavior_summary_list.high_F_count(beh_idx);
        high_J_count = behavior_summary_list.high_J_count(beh_idx);
        total_F_count = behavior_summary_list.total_F_count(beh_idx);
        total_trials  = behavior_summary_list.total_trials(beh_idx);
        total_F_rate  = behavior_summary_list.total_F_rate(beh_idx);
    else
        warning('%s 在行为汇总表中未找到。', subj_id);
        low_F_count = NaN; low_J_count = NaN;
        mid_F_count = NaN; mid_J_count = NaN;
        high_F_count = NaN; high_J_count = NaN;
        total_F_count = NaN; total_trials = NaN; total_F_rate = NaN;
    end

    %% ---------- Outcome bin 自动识别 ----------
    outcome_eventlist_file = fullfile(subj_path, 'outcome_eventlist.txt');
    [desc_source, descs] = get_outcome_bin_descs(ERP, outcome_eventlist_file);

    [low_correct_bins, mid_correct_bins, high_correct_bins, ...
     low_error_bins,   mid_error_bins,   high_error_bins, ...
     correct_bins, error_bins] = classify_outcome_bins(descs);

    bin_ok = ~isempty(low_correct_bins) && ~isempty(mid_correct_bins) && ~isempty(high_correct_bins) && ...
             ~isempty(low_error_bins)   && ~isempty(mid_error_bins)   && ~isempty(high_error_bins) && ...
             ~isempty(correct_bins)     && ~isempty(error_bins);

    fprintf('bin来源：%s\n', desc_source);
    fprintf('Correct bins = [%s]\n', bins_to_str(correct_bins));
    fprintf('Error   bins = [%s]\n', bins_to_str(error_bins));

    bin_check_rows(end+1,:) = { ...
        subj_id, string(erp_file), string(desc_source), bin_ok, ...
        string(bins_to_str(low_correct_bins)), string(bins_to_str(mid_correct_bins)), string(bins_to_str(high_correct_bins)), ...
        string(bins_to_str(low_error_bins)),   string(bins_to_str(mid_error_bins)),   string(bins_to_str(high_error_bins)), ...
        string(bins_to_str(correct_bins)), string(bins_to_str(error_bins)), ...
        string(get_descs_for_bins(descs, correct_bins)), string(get_descs_for_bins(descs, error_bins)), ...
        numel(correct_bins), numel(error_bins)}; %#ok<AGROW>

    if ~bin_ok
        warning('%s 的 Outcome bin 识别不完整，跳过ERP指标提取。', subj_id);
    end

    %% ---------- Fz / FCz 自动查找并提取指标 ----------
    ch_indices = nan(1, numel(target_channels));
    abs_means  = nan(1, numel(target_channels));
    neg_maxes  = nan(1, numel(target_channels));

    if bin_ok
        tw_idx = find(ERP.times >= time_win(1) & ERP.times <= time_win(2));
        if isempty(tw_idx)
            warning('%s 的 ERP.times 中没有时间窗 [%d %d] ms。', subj_id, time_win(1), time_win(2));
        else
            for c = 1:numel(target_channels)
                ch = target_channels{c};
                [ch_idx, ch_label] = find_channel_idx(ERP, ch);
                ch_indices(c) = ch_idx;

                if isnan(ch_idx)
                    warning('%s 未找到通道 %s。', subj_id, ch);
                    continue;
                end

                correct_wave = weighted_average_bins(ERP, ch_idx, correct_bins);
                error_wave   = weighted_average_bins(ERP, ch_idx, error_bins);

                if isempty(correct_wave) || isempty(error_wave) || all(isnan(correct_wave)) || all(isnan(error_wave))
                    warning('%s 的 %s 无法生成Correct/Error合并波形。', subj_id, ch);
                    continue;
                end

                diff_wave = error_wave - correct_wave;
                diff_seg  = diff_wave(tw_idx);

                abs_mean = mean(abs(diff_seg), 'omitnan');   % |Error - Correct| 平均波幅
                neg_max  = min(diff_seg, [], 'omitnan');     % Error - Correct 最负值

                abs_means(c) = abs_mean;
                neg_maxes(c) = neg_max;

                fprintf('%s | %s(%d) | AbsMean=%.4f | NegMax=%.4f | TotalFRate=%.2f\n', ...
                    subj_id, ch_label, ch_idx, abs_mean, neg_max, total_F_rate);
            end
        end
    end

    both_channels_ok = all(~isnan(ch_indices));
    metrics_ok = all(~isnan(abs_means)) && all(~isnan(neg_maxes));
    final_include = behavior_ok && bin_ok && both_channels_ok && metrics_ok && ~isnan(total_F_rate);

    subject_rows(end+1,:) = { ...
        subj_id, string(erp_file), behavior_ok, bin_ok, final_include, ...
        low_F_count, low_J_count, mid_F_count, mid_J_count, high_F_count, high_J_count, ...
        total_F_count, total_trials, total_F_rate, ...
        ch_indices(1), abs_means(1), neg_maxes(1), ...
        ch_indices(2), abs_means(2), neg_maxes(2), ...
        string(bins_to_str(correct_bins)), string(bins_to_str(error_bins))}; %#ok<AGROW>
end

%% ========= 汇总表 =========
if isempty(subject_rows)
    error('没有成功生成任何被试级结果。');
end

subject_tbl = cell2table(subject_rows, ...
    'VariableNames', {'subject_id','erp_file','behavior_ok','bin_ok','final_include', ...
                      'low_F_count','low_J_count','mid_F_count','mid_J_count','high_F_count','high_J_count', ...
                      'total_F_count','total_trials','total_F_rate', ...
                      'Fz_index','Fz_absmean_250_460','Fz_negmax_250_460', ...
                      'FCz_index','FCz_absmean_250_460','FCz_negmax_250_460', ...
                      'correct_bins','error_bins'});

subject_tbl = sortrows(subject_tbl, 'subject_id');

bin_check_tbl = cell2table(bin_check_rows, ...
    'VariableNames', {'subject_id','erp_file','desc_source','bin_ok', ...
                      'low_correct_bins','mid_correct_bins','high_correct_bins', ...
                      'low_error_bins','mid_error_bins','high_error_bins', ...
                      'all_correct_bins','all_error_bins', ...
                      'correct_bin_descs','error_bin_descs', ...
                      'n_correct_bins','n_error_bins'});

bin_check_tbl = sortrows(bin_check_tbl, 'subject_id');

writetable(subject_tbl, fullfile(dir_subject, 'subject_level_outcome_behavior_results.xlsx'));
writetable(subject_tbl(subject_tbl.final_include == true, :), fullfile(dir_subject, 'subject_level_outcome_behavior_results_includedOnly.xlsx'));
writetable(bin_check_tbl, fullfile(dir_bincheck, 'outcome_bin_check_summary.xlsx'));

fprintf('\n名单总人数：%d\n', numel(list_subject_ids));
fprintf('最终完整纳入人数（行为+bin+Fz/FCz+指标齐全）：%d\n', sum(subject_tbl.final_include));

%% ========= 相关分析 =========
corr_rows = {};

metric_defs = { ...
    'Fz_absmean_250_460',  'Fz',  'AbsMean', 'Outcome | Fz | |错误-正确|平均波幅 | 250-460 ms'; ...
    'Fz_negmax_250_460',   'Fz',  'NegMax',  'Outcome | Fz | 负向最大值 | Error-Correct | 250-460 ms'; ...
    'FCz_absmean_250_460', 'FCz', 'AbsMean', 'Outcome | FCz | |错误-正确|平均波幅 | 250-460 ms'; ...
    'FCz_negmax_250_460',  'FCz', 'NegMax',  'Outcome | FCz | 负向最大值 | Error-Correct | 250-460 ms'};

for i = 1:size(metric_defs,1)
    varname   = metric_defs{i,1};
    ch        = metric_defs{i,2};
    metric    = metric_defs{i,3};
    graphname = metric_defs{i,4};

    x = subject_tbl.(varname);
    y = subject_tbl.total_F_rate;

    valid = ~isnan(x) & ~isnan(y);
    n = sum(valid);

    pearson_r = NaN; pearson_p = NaN;
    spearman_r = NaN; spearman_p = NaN;

    if n >= 3
        xv = x(valid);
        yv = y(valid);

        [pearson_r, pearson_p]   = corr(xv, yv, 'type', 'Pearson', 'rows', 'complete');
        [spearman_r, spearman_p] = corr(xv, yv, 'type', 'Spearman', 'rows', 'complete');

        if strcmpi(metric, 'AbsMean')
            save_file = fullfile(dir_corr_abs, sprintf('%s__AbsMean_%s.png', ch, win_label));
            xlab = '|错误(J)-正确(F)| 平均波幅';
        else
            save_file = fullfile(dir_corr_neg, sprintf('%s__NegMax_%s.png', ch, win_label));
            xlab = '错误(J)-正确(F) 负向最大值';
        end

        plot_corr_with_ci_multiline( ...
            xv, yv, graphname, xlab, ...
            '总按F键比例（仅9种正式金额） (%)', ...
            spearman_r, spearman_p, pearson_r, pearson_p, n, save_file);
    end

    corr_rows(end+1,:) = {ch, metric, win_label, n, pearson_r, pearson_p, spearman_r, spearman_p}; %#ok<AGROW>
end

corr_tbl = cell2table(corr_rows, ...
    'VariableNames', {'Channel','Metric','Window','n','Pearson_r','Pearson_p','Spearman_r','Spearman_p'});

writetable(corr_tbl, fullfile(dir_subject, 'outcome_correlation_summary.xlsx'));

%% ========= 整理显著相关 =========
sig_idx = corr_tbl.Pearson_p < 0.05 | corr_tbl.Spearman_p < 0.05;
sig_corr_tbl = corr_tbl(sig_idx, :);
writetable(sig_corr_tbl, fullfile(dir_sig, 'significant_correlations.xlsx'));

for i = 1:height(sig_corr_tbl)
    ch = char(sig_corr_tbl.Channel(i));
    metric = char(sig_corr_tbl.Metric(i));

    if strcmpi(metric, 'AbsMean')
        src_plot = fullfile(dir_corr_abs, sprintf('%s__AbsMean_%s.png', ch, win_label));
        dst_plot = fullfile(dir_sig_plot, sprintf('%s__AbsMean_%s__significant.png', ch, win_label));
    else
        src_plot = fullfile(dir_corr_neg, sprintf('%s__NegMax_%s.png', ch, win_label));
        dst_plot = fullfile(dir_sig_plot, sprintf('%s__NegMax_%s__significant.png', ch, win_label));
    end

    if exist(src_plot, 'file')
        copyfile(src_plot, dst_plot);
    end
end

%% ========= 说明文件 =========
txt_file = fullfile(result_dir, 'README_results.txt');
fid = fopen(txt_file, 'w', 'n', 'UTF-8');
if fid ~= -1
    fprintf(fid, 'Outcome阶段：错误(J)-正确(F) 与 总F比例 的相关分析\n\n');
    fprintf(fid, 'root_path = %s\n', root_path);
    fprintf(fid, '名单文件 = %s\n', list_file);
    fprintf(fid, '行为文件 = %s\n\n', behavior_file);

    fprintf(fid, '行为统计口径：\n');
    fprintf(fid, '仅统计9种正式金额：0.01, 0.02, 0.03, 0.1, 0.2, 0.3, 1, 2, 3\n');
    fprintf(fid, '总F比例 = (低F + 中F + 高F) / (低F+低J+中F+中J+高F+高J) * 100\n\n');

    fprintf(fid, 'ERP分析口径：\n');
    fprintf(fid, '阶段：Outcome\n');
    fprintf(fid, '电极：Fz, FCz（逐被试自动查找）\n');
    fprintf(fid, '时间窗：250-460 ms\n');
    fprintf(fid, 'Correct/Error bins：逐被试自动从 ERP.bindescr 或 outcome_eventlist.txt 识别\n');
    fprintf(fid, 'Correct = 所有“正确”bin合并（含低/中/高、正/反面）\n');
    fprintf(fid, 'Error   = 所有“错误”bin合并（含低/中/高、正/反面）\n');
    fprintf(fid, '差值波 = Error - Correct\n');
    fprintf(fid, '绝对值平均波幅 = mean(abs(Error - Correct))\n');
    fprintf(fid, '负向最大值 = min(Error - Correct)\n\n');

    fprintf(fid, '相关分析：\n');
    fprintf(fid, '每个图标题三行显示：\n');
    fprintf(fid, '1) 图名\n');
    fprintf(fid, '2) Spearman\n');
    fprintf(fid, '3) Pearson\n');
    fprintf(fid, '拟合线带95%% CI\n');
    fprintf(fid, '显著标准：Spearman 或 Pearson 任一 p < .05\n\n');

    fprintf(fid, '被试人数：\n');
    fprintf(fid, '名单中可识别被试数：%d\n', numel(list_subject_ids));
    fprintf(fid, '最终完整纳入人数：%d\n\n', sum(subject_tbl.final_include));

    fprintf(fid, '主要输出：\n');
    fprintf(fid, '01_behavior_tables\\behavior_summary_all_formal9amounts.xlsx\n');
    fprintf(fid, '01_behavior_tables\\behavior_summary_listSubjects_formal9amounts.xlsx\n');
    fprintf(fid, '02_bin_checks\\outcome_bin_check_summary.xlsx\n');
    fprintf(fid, '03_subject_level_tables\\subject_level_outcome_behavior_results.xlsx\n');
    fprintf(fid, '03_subject_level_tables\\subject_level_outcome_behavior_results_includedOnly.xlsx\n');
    fprintf(fid, '03_subject_level_tables\\outcome_correlation_summary.xlsx\n');
    fprintf(fid, '04_correlation_plots\\AbsMean\\*.png\n');
    fprintf(fid, '04_correlation_plots\\NegMax\\*.png\n');
    fprintf(fid, '05_significant_results\\significant_correlations.xlsx\n');
    fprintf(fid, '05_significant_results\\significant_correlation_plots\\*.png\n');
    fclose(fid);
end

fprintf('\n全部完成。\n');
fprintf('结果总文件夹：%s\n', result_dir);
fprintf('行为汇总（全部被试）：%s\n', fullfile(dir_beh, 'behavior_summary_all_formal9amounts.xlsx'));
fprintf('行为汇总（名单被试）：%s\n', fullfile(dir_beh, 'behavior_summary_listSubjects_formal9amounts.xlsx'));
fprintf('bin检查表：%s\n', fullfile(dir_bincheck, 'outcome_bin_check_summary.xlsx'));
fprintf('被试级总表：%s\n', fullfile(dir_subject, 'subject_level_outcome_behavior_results.xlsx'));
fprintf('纳入被试总表：%s\n', fullfile(dir_subject, 'subject_level_outcome_behavior_results_includedOnly.xlsx'));
fprintf('相关汇总表：%s\n', fullfile(dir_subject, 'outcome_correlation_summary.xlsx'));
fprintf('显著结果文件夹：%s\n', dir_sig);

%% ========================= 局部函数 =========================

function erp_file = resolve_erp_path(raw_erp_file, root_path)
    erp_file = '';

    if isempty(raw_erp_file)
        return;
    end

    if exist(raw_erp_file, 'file')
        erp_file = raw_erp_file;
        return;
    end

    raw_erp_file = strrep(raw_erp_file, '/', filesep);
    raw_erp_file = strrep(raw_erp_file, '\', filesep);

    parent_dir = fileparts(root_path);
    cand = {};

    if startsWith(raw_erp_file, ['.' filesep])
        cand{end+1} = fullfile(parent_dir, raw_erp_file(3:end)); %#ok<AGROW>
    end

    cand{end+1} = fullfile(root_path, raw_erp_file);   %#ok<AGROW>
    cand{end+1} = fullfile(parent_dir, raw_erp_file);  %#ok<AGROW>

    for i = 1:numel(cand)
        if exist(cand{i}, 'file')
            erp_file = cand{i};
            return;
        end
    end
end

function subj_id = extract_subject_id_from_text(txt)
    subj_id = "";
    if isempty(txt)
        return;
    end

    txt = string(txt);
    tok = regexp(txt, '(s\d+)', 'tokens', 'once', 'ignorecase');
    if ~isempty(tok)
        subj_id = lower(string(tok{1}));
    end
end

function numv = normalize_subject_column(x)
    if isnumeric(x)
        numv = double(x);
        return;
    end

    xs = strip(string(x));
    xs(xs=="") = missing;

    numv = nan(numel(xs),1);
    for i = 1:numel(xs)
        if ismissing(xs(i))
            continue;
        end

        tok = regexp(xs(i), '(\d+)', 'tokens', 'once');
        if ~isempty(tok)
            numv(i) = str2double(tok{1});
        else
            tmp = str2double(xs(i));
            if ~isnan(tmp)
                numv(i) = tmp;
            end
        end
    end
end

function moneyv = normalize_money_column(x)
    if isnumeric(x)
        moneyv = round(double(x), 3);
        return;
    end

    xs = strip(string(x));
    xs = replace(xs, '元', '');
    xs = replace(xs, ',', '');
    xs(xs=="") = missing;

    moneyv = nan(numel(xs),1);
    for i = 1:numel(xs)
        if ismissing(xs(i))
            continue;
        end
        moneyv(i) = str2double(xs(i));
    end
    moneyv = round(moneyv, 3);
end

function out = to_numeric_safe(x)
    if isnumeric(x)
        out = double(x);
        return;
    end

    xs = strip(string(x));
    xs = replace(xs, ',', '');
    xs(xs=="") = missing;

    out = nan(numel(xs),1);
    for i = 1:numel(xs)
        if ismissing(xs(i))
            continue;
        end
        out(i) = str2double(xs(i));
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

function [desc_source, descs] = get_outcome_bin_descs(ERP, eventlist_file)
    desc_source = "none";
    descs = strings(1, 0);

    % 先用 ERP.bindescr
    if isfield(ERP, 'bindescr') && ~isempty(ERP.bindescr)
        nbin = numel(ERP.bindescr);
        descs = strings(1, nbin);
        for b = 1:nbin
            try
                descs(b) = string(strtrim(ERP.bindescr{b}));
            catch
                descs(b) = "";
            end
        end

        if any(descs ~= "")
            desc_source = "ERP.bindescr";
            return;
        end
    end

    % 再用 outcome_eventlist.txt 头部
    if exist(eventlist_file, 'file')
        try
            bin_map = parse_eventlist_header_bin_map(eventlist_file);
            if ~isempty(bin_map)
                keys_bin = cell2mat(keys(bin_map));
                max_bin = max(keys_bin);
                descs = strings(1, max_bin);
                for k = 1:numel(keys_bin)
                    descs(keys_bin(k)) = string(bin_map(keys_bin(k)));
                end
                desc_source = "outcome_eventlist_header";
                return;
            end
        catch
        end
    end
end

function resp_map = parse_eventlist_header_bin_map(filename)
    txt = fileread(filename);
    lines = regexp(txt, '\r\n|\n|\r', 'split');

    resp_map = containers.Map('KeyType', 'double', 'ValueType', 'char');

    for ii = 1:numel(lines)
        line = strtrim(lines{ii});
        if startsWith(line, 'bin ', 'IgnoreCase', true)
            tok = regexp(line, '^bin\s+(\d+),\s*#\s*\d+,\s*(.+)$', 'tokens', 'once', 'ignorecase');
            if ~isempty(tok)
                b = str2double(tok{1});
                desc = strtrim(tok{2});
                resp_map(b) = desc;
            end
        end
    end
end

function [low_correct_bins, mid_correct_bins, high_correct_bins, ...
          low_error_bins, mid_error_bins, high_error_bins, ...
          correct_bins, error_bins] = classify_outcome_bins(descs)

    nbin = numel(descs);
    low_correct_bins  = [];
    mid_correct_bins  = [];
    high_correct_bins = [];
    low_error_bins    = [];
    mid_error_bins    = [];
    high_error_bins   = [];
    correct_bins      = [];
    error_bins        = [];

    if isempty(descs)
        return;
    end

    for b = 1:nbin
        desc = string(descs(b));
        if strlength(desc) == 0
            continue;
        end

        has_low  = contains(desc, "低");
        has_mid  = contains(desc, "中");
        has_high = contains(desc, "高");
        has_correct = contains(desc, "正确");
        has_error   = contains(desc, "错误");

        if has_correct
            correct_bins(end+1) = b; %#ok<AGROW>
            if has_low
                low_correct_bins(end+1) = b; %#ok<AGROW>
            elseif has_mid
                mid_correct_bins(end+1) = b; %#ok<AGROW>
            elseif has_high
                high_correct_bins(end+1) = b; %#ok<AGROW>
            end
        end

        if has_error
            error_bins(end+1) = b; %#ok<AGROW>
            if has_low
                low_error_bins(end+1) = b; %#ok<AGROW>
            elseif has_mid
                mid_error_bins(end+1) = b; %#ok<AGROW>
            elseif has_high
                high_error_bins(end+1) = b; %#ok<AGROW>
            end
        end
    end

    low_correct_bins  = unique(low_correct_bins,  'stable');
    mid_correct_bins  = unique(mid_correct_bins,  'stable');
    high_correct_bins = unique(high_correct_bins, 'stable');
    low_error_bins    = unique(low_error_bins,    'stable');
    mid_error_bins    = unique(mid_error_bins,    'stable');
    high_error_bins   = unique(high_error_bins,   'stable');

    correct_bins = unique([low_correct_bins, mid_correct_bins, high_correct_bins], 'stable');
    error_bins   = unique([low_error_bins, mid_error_bins, high_error_bins], 'stable');
end

function txt = bins_to_str(bins)
    if isempty(bins)
        txt = '';
    else
        txt = strjoin(string(bins), ',');
    end
end

function txt = get_descs_for_bins(descs, bins)
    if isempty(bins)
        txt = '';
        return;
    end

    out = strings(1, numel(bins));
    for i = 1:numel(bins)
        b = bins(i);
        if b >= 1 && b <= numel(descs)
            out(i) = string(descs(b));
        else
            out(i) = "";
        end
    end
    txt = strjoin(out, ' | ');
end

function wave = weighted_average_bins(ERP, ch_idx, bins)
    wave = [];

    if isempty(bins)
        return;
    end

    if ~isfield(ERP, 'bindata') || isempty(ERP.bindata)
        return;
    end

    try
        all_wave = nan(numel(bins), size(ERP.bindata,2));
        for i = 1:numel(bins)
            b = bins(i);
            tmp = squeeze(ERP.bindata(ch_idx, :, b));
            all_wave(i,:) = double(tmp(:))';
        end
    catch
        return;
    end

    w = get_bin_weights(ERP, bins);

    if isempty(w) || all(isnan(w)) || sum(w(~isnan(w))) <= 0
        wave = mean(all_wave, 1, 'omitnan');
        return;
    end

    w = double(w(:));
    w(isnan(w)) = 0;

    if all(w == 0)
        wave = mean(all_wave, 1, 'omitnan');
        return;
    end

    weighted_sum = nansum(all_wave .* w, 1);
    denom = sum(w);
    if denom > 0
        wave = weighted_sum ./ denom;
    else
        wave = mean(all_wave, 1, 'omitnan');
    end
end

function w = get_bin_weights(ERP, bins)
    w = [];

    try
        if isfield(ERP, 'ntrials') && isstruct(ERP.ntrials) && isfield(ERP.ntrials, 'accepted')
            acc = ERP.ntrials.accepted;
            acc = double(acc(:)');
            w = acc(bins);
            return;
        end
    catch
    end

    try
        if isfield(ERP, 'ntrials') && isnumeric(ERP.ntrials)
            acc = double(ERP.ntrials(:)');
            w = acc(bins);
            return;
        end
    catch
    end
end

function plot_corr_with_ci_multiline(x, y, graph_name, xlab, ylab, spearman_r, spearman_p, pearson_r, pearson_p, n, save_file)
    fig = figure('Visible','off','Color','w'); 
    hold on;

    scatter(x, y, 42, 'filled', ...
        'MarkerFaceColor', [0.15 0.35 0.75], ...
        'MarkerEdgeColor', [0.15 0.35 0.75]);

    if exist('fitlm','file') == 2 && numel(unique(x)) >= 2
        mdl = fitlm(x, y);
        x_line = linspace(min(x), max(x), 200)';
        [y_pred, y_ci] = predict(mdl, x_line);

        fill([x_line; flipud(x_line)], [y_ci(:,1); flipud(y_ci(:,2))], ...
            [0.75 0.75 0.75], 'FaceAlpha', 0.35, 'EdgeColor', 'none');
        plot(x_line, y_pred, 'k-', 'LineWidth', 1.8);
    elseif numel(unique(x)) >= 2
        pfit = polyfit(x, y, 1);
        x_line = linspace(min(x), max(x), 200);
        y_line = polyval(pfit, x_line);
        plot(x_line, y_line, 'k-', 'LineWidth', 1.8);
    end

    xlabel(xlab, 'Interpreter', 'none');
    ylabel(ylab, 'Interpreter', 'none');

    title_str = sprintf('%s\nSpearman rho = %.4f, p = %.4f\nPearson r = %.4f, p = %.4f, n = %d', ...
        graph_name, spearman_r, spearman_p, pearson_r, pearson_p, n);

    title(title_str, 'Interpreter', 'none');
    grid on;
    box on;

    saveas(fig, save_file);
    close(fig);
end