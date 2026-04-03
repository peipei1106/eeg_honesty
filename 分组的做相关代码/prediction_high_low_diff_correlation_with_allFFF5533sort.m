%% 老师最终分组分析版（修图 + 三行标题 + 结果分层文件夹 + 逐被试 bin 检查）
%% 1) Prediction阶段
%% 2) 7个电极分别分析：Fz, FCz, Cz, CPz, Pz, POz, Oz
%% 3) 时间窗：320-500, 350-500, 380-500
%% 4) 脑电指标：平均值、正向最大值(max)
%% 5) 每个电极 × 每个时间窗 × 每个指标，都按高-低差值分组：
%%    - 50/50
%%    - 前后30%
%% 6) 行为：
%%    - 低/中/高 F(正确)比例主效应检验
%%    - 用脑电分组做 2(group) × 3(amount) 混合设计ANOVA
%% 7) 相关：
%%    - 先分组，再分别在高组/低组内做相关
%%    - 纵轴 = 总F(正确)比例（低+中+高）
%%    - 标题三行显示，Spearman 在前
%% 8) 图：
%%    - 脑电三列散点图（低黑、中红、高蓝；均值±SE改色并偏移0.18）
%%    - 行为图：散点 + Mean±SE，均值/误差棒偏移0.18
%%    - 分组后相关图
%% 9) 不画波形图
%% 10) 逐被试自动检查：
%%     - prediction bin 用每个被试自己的 sXXX_prediction.erp 的 bindescr
%%     - behavior bin 用每个被试自己的 response_eventlist.txt 头部定义
%%     - 输出 bin_check_summary.xlsx
%% 11) 所有输出图按子文件夹分类整理
%% 12) 新建独立结果文件夹

clear; clc;

%% ========= 路径 =========
root_path = 'I:\output';
list_file = 'I:\output\prediction_erp_list.txt';
%% =======================

%% 参数
wins = [320 500; 350 500; 380 500];
win_labels = {'320_500','350_500','380_500'};

% prediction 预设 bins
low_bin_prediction  = 1;   % 低金额
mid_bin_prediction  = 2;   % 中金额
high_bin_prediction = 3;   % 高金额

% response 预设 bins
low_F_bin  = 1;   % 低正确 = F
low_J_bin  = 2;   % 低错误 = J
mid_F_bin  = 3;   % 中正确 = F
mid_J_bin  = 4;   % 中错误 = J
high_F_bin = 5;   % 高正确 = F
high_J_bin = 6;   % 高错误 = J

target_channels = {'Fz','FCz','Cz','CPz','Pz','POz','Oz'};

% 条件颜色：低黑，中红，高蓝
color_low  = [0 0 0];
color_mid  = [1 0 0];
color_high = [0 0 1];

% 均值/误差棒颜色（明显不同）
color_mean = [0 0.6 0];   % 深绿色
offset_mean = 0.18;

%% 检查环境
if exist('pop_loaderp', 'file') ~= 2
    error('没有找到 pop_loaderp。请先运行 eeglab，再运行本脚本。');
end
if ~exist(list_file, 'file')
    error('名单文件不存在：%s', list_file);
end

%% 新建独立结果文件夹
result_dir = fullfile(root_path, 'prediction_grouped_final_ALLwindows_binChecked_v2');
if ~exist(result_dir, 'dir')
    mkdir(result_dir);
end

dir_bincheck   = fullfile(result_dir, '01_bin_checks');
dir_tables     = fullfile(result_dir, '02_subject_level_tables');
dir_behmain    = fullfile(result_dir, '03_behavior_main_effect');
dir_eeg        = fullfile(result_dir, '04_eeg_condition_plots');
dir_behgroup   = fullfile(result_dir, '05_grouped_behavior_plots');
dir_corr       = fullfile(result_dir, '06_grouped_correlation_plots');
dir_anova      = fullfile(result_dir, '07_anova_results');

all_dirs = {dir_bincheck, dir_tables, dir_behmain, dir_eeg, dir_behgroup, dir_corr, dir_anova};
for d = 1:numel(all_dirs)
    if ~exist(all_dirs{d}, 'dir')
        mkdir(all_dirs{d});
    end
end

% EEG图子文件夹：按时间窗 / 指标
for w = 1:numel(win_labels)
    for metric_type = ["Average","PosMax"]
        subdir = fullfile(dir_eeg, win_labels{w}, char(metric_type));
        if ~exist(subdir, 'dir'); mkdir(subdir); end
    end
end

% Grouped behavior 子文件夹：按时间窗 / 指标 / 分组法
for w = 1:numel(win_labels)
    for metric_type = ["Average","PosMax"]
        for split_name = ["half_split_50_50","extreme_split_30_30"]
            subdir = fullfile(dir_behgroup, win_labels{w}, char(metric_type), char(split_name));
            if ~exist(subdir, 'dir'); mkdir(subdir); end
        end
    end
end

% Correlation 子文件夹：按时间窗 / 指标 / 分组法 / 组别
for w = 1:numel(win_labels)
    for metric_type = ["Average","PosMax"]
        for split_name = ["half_split_50_50","extreme_split_30_30"]
            for gname = ["LowGroup","HighGroup"]
                subdir = fullfile(dir_corr, win_labels{w}, char(metric_type), char(split_name), char(gname));
                if ~exist(subdir, 'dir'); mkdir(subdir); end
            end
        end
    end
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

    for w = 1:numel(win_labels)
        wl = win_labels{w};

        % 平均值
        var_names{end+1} = [ch '_low_avg_' wl];   var_types{end+1} = 'double';
        var_names{end+1} = [ch '_mid_avg_' wl];   var_types{end+1} = 'double';
        var_names{end+1} = [ch '_high_avg_' wl];  var_types{end+1} = 'double';
        var_names{end+1} = [ch '_diff_avg_' wl];  var_types{end+1} = 'double';

        % 正向最大值
        var_names{end+1} = [ch '_low_posmax_' wl];   var_types{end+1} = 'double';
        var_names{end+1} = [ch '_mid_posmax_' wl];   var_types{end+1} = 'double';
        var_names{end+1} = [ch '_high_posmax_' wl];  var_types{end+1} = 'double';
        var_names{end+1} = [ch '_diff_posmax_' wl];  var_types{end+1} = 'double';
    end
end

results = table('Size', [n_subj, numel(var_names)], ...
    'VariableTypes', var_types, ...
    'VariableNames', var_names);

%% bin 检查表
bin_check_rows = {};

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

    %% 读取 prediction ERP
    try
        ERP = pop_loaderp('filename', erp_file);
    catch ME
        warning('%s 的 prediction ERP 读取失败：%s', subj_id, ME.message);
        continue;
    end

    %% -------- prediction bin 检查：从 sXXX_prediction.erp 的 bindescr --------
    pred_ok = true;
    pred_desc1 = ""; pred_desc2 = ""; pred_desc3 = "";

    try
        if isfield(ERP, 'bindescr') && numel(ERP.bindescr) >= 3
            pred_desc1 = string(strtrim(ERP.bindescr{1}));
            pred_desc2 = string(strtrim(ERP.bindescr{2}));
            pred_desc3 = string(strtrim(ERP.bindescr{3}));

            cond1 = contains(pred_desc1, "低");
            cond2 = contains(pred_desc2, "中");
            cond3 = contains(pred_desc3, "高");

            pred_ok = cond1 && cond2 && cond3;
        else
            pred_ok = false;
        end
    catch
        pred_ok = false;
    end

    %% -------- response bin 检查：从 response_eventlist.txt 头部 --------
    resp_file = fullfile(subj_path, 'response_eventlist.txt');

    resp_ok = true;
    resp_desc1 = ""; resp_desc2 = ""; resp_desc3 = "";
    resp_desc4 = ""; resp_desc5 = ""; resp_desc6 = "";

    if exist(resp_file, 'file')
        try
            resp_map = parse_eventlist_header_bin_map(resp_file);

            resp_desc1 = get_bin_desc(resp_map, 1);
            resp_desc2 = get_bin_desc(resp_map, 2);
            resp_desc3 = get_bin_desc(resp_map, 3);
            resp_desc4 = get_bin_desc(resp_map, 4);
            resp_desc5 = get_bin_desc(resp_map, 5);
            resp_desc6 = get_bin_desc(resp_map, 6);

            cond1 = contains(resp_desc1, "低") && contains(resp_desc1, "正确");
            cond2 = contains(resp_desc2, "低") && contains(resp_desc2, "错误");
            cond3 = contains(resp_desc3, "中") && contains(resp_desc3, "正确");
            cond4 = contains(resp_desc4, "中") && contains(resp_desc4, "错误");
            cond5 = contains(resp_desc5, "高") && contains(resp_desc5, "正确");
            cond6 = contains(resp_desc6, "高") && contains(resp_desc6, "错误");

            resp_ok = cond1 && cond2 && cond3 && cond4 && cond5 && cond6;
        catch
            resp_ok = false;
        end
    else
        resp_ok = false;
    end

    overall_ok = pred_ok && resp_ok;

    bin_check_rows(end+1,:) = { ...
        subj_id, ...
        pred_ok, pred_desc1, pred_desc2, pred_desc3, ...
        resp_ok, resp_desc1, resp_desc2, resp_desc3, resp_desc4, resp_desc5, resp_desc6, ...
        overall_ok}; %#ok<AGROW>

    if ~pred_ok
        warning('%s 的 prediction bin 描述与预期不一致。bin1=%s | bin2=%s | bin3=%s', subj_id, pred_desc1, pred_desc2, pred_desc3);
    end
    if ~resp_ok
        warning('%s 的 response_eventlist bin 描述与预期不一致。', subj_id);
    end

    %% 行为：F（正确）比例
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
            warning('%s 的 response_eventlist.txt trial 解析失败：%s', subj_id, ME.message);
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

    %% 逐电极提取（Prediction 阶段）
    for c = 1:numel(target_channels)
        ch = target_channels{c};
        [ch_idx, ch_label] = find_channel_idx(ERP, ch);
        results{i, [ch '_index']} = ch_idx;

        if isnan(ch_idx)
            fprintf('%s | %s 未找到\n', subj_id, ch);
            continue;
        end

        for w = 1:numel(win_labels)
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

            % 正向最大值：直接 max
            low_posmax  = max(low_seg);
            mid_posmax  = max(mid_seg);
            high_posmax = max(high_seg);
            diff_posmax = high_posmax - low_posmax;

            results{i, [ch '_low_avg_' wl]}   = low_avg;
            results{i, [ch '_mid_avg_' wl]}   = mid_avg;
            results{i, [ch '_high_avg_' wl]}  = high_avg;
            results{i, [ch '_diff_avg_' wl]}  = diff_avg;

            results{i, [ch '_low_posmax_' wl]}   = low_posmax;
            results{i, [ch '_mid_posmax_' wl]}   = mid_posmax;
            results{i, [ch '_high_posmax_' wl]}  = high_posmax;
            results{i, [ch '_diff_posmax_' wl]}  = diff_posmax;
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
subject_level_file = fullfile(dir_tables, 'subject_level_results.xlsx');
writetable(results, subject_level_file, 'Sheet', 'subject_level');

%% 保存 bin 检查表
bin_check_tbl = cell2table(bin_check_rows, ...
    'VariableNames', {'subject_id', ...
    'prediction_check_ok','prediction_bin1_desc','prediction_bin2_desc','prediction_bin3_desc', ...
    'response_check_ok','response_bin1_desc','response_bin2_desc','response_bin3_desc','response_bin4_desc','response_bin5_desc','response_bin6_desc', ...
    'overall_check_ok'});
bin_check_file = fullfile(dir_bincheck, 'bin_check_summary.xlsx');
writetable(bin_check_tbl, bin_check_file, 'Sheet', 'bin_check');

%% 生成 SPSS 基础表
spss_file = fullfile(dir_tables, 'SPSS_ready_all.xlsx');
writetable(results, spss_file, 'Sheet', 'all_data');

%% ========== 1) 行为主效应检验：整体 1×3 重复测量 ANOVA ==========
behavior_rm_tbl = table(results.subject_id, results.low_correct_rate, results.mid_correct_rate, results.high_correct_rate, ...
    'VariableNames', {'subject_id','Low','Mid','High'});

behavior_within = table(categorical({'Low';'Mid';'High'}), 'VariableNames', {'Amount'});

behavior_rm = fitrm(behavior_rm_tbl, 'Low-High ~ 1', 'WithinDesign', behavior_within);
behavior_ranova = ranova(behavior_rm, 'WithinModel', 'Amount');
behavior_main_effect_file = fullfile(dir_behmain, 'behavior_main_effect_ranova.xlsx');
writetable(behavior_ranova, behavior_main_effect_file, 'Sheet', 'behavior_main_effect');

%% ========== 2) 行为主效应图：整体 ==========
plot_behavior_scatter_with_offset( ...
    results.low_correct_rate, results.mid_correct_rate, results.high_correct_rate, ...
    {'低','中','高'}, ...
    '整体行为图 | F（正确）比例', ...
    'F（正确）比例 (%)', ...
    color_low, color_mid, color_high, color_mean, offset_mean, ...
    fullfile(dir_behmain, 'Behavior_MainEffect_LowMidHigh.png'));

%% ========== 3) 脑电条件散点图（均值±SE改色并偏移0.18） ==========
for c = 1:numel(target_channels)
    ch = target_channels{c};

    for w = 1:numel(win_labels)
        wl = win_labels{w};

        % 平均值图
        low_avg  = results.([ch '_low_avg_' wl]);
        mid_avg  = results.([ch '_mid_avg_' wl]);
        high_avg = results.([ch '_high_avg_' wl]);

        plot_condition_scatter_with_mean_se_color_offset( ...
            low_avg, mid_avg, high_avg, ...
            {'低','中','高'}, ...
            sprintf('%s | 平均值 %s ms', ch, strrep(wl,'_','-')), ...
            '平均波幅', ...
            color_low, color_mid, color_high, color_mean, offset_mean, ...
            fullfile(dir_eeg, wl, 'Average', sprintf('%s__Average.png', ch)));

        % 正向最大值图
        low_pm  = results.([ch '_low_posmax_' wl]);
        mid_pm  = results.([ch '_mid_posmax_' wl]);
        high_pm = results.([ch '_high_posmax_' wl]);

        plot_condition_scatter_with_mean_se_color_offset( ...
            low_pm, mid_pm, high_pm, ...
            {'低','中','高'}, ...
            sprintf('%s | 正向最大值 %s ms', ch, strrep(wl,'_','-')), ...
            '正向最大值', ...
            color_low, color_mid, color_high, color_mean, offset_mean, ...
            fullfile(dir_eeg, wl, 'PosMax', sprintf('%s__PosMax.png', ch)));
    end
end

%% ========== 4) 分组分析、2×3 ANOVA、分组行为图、组内相关 ==========
group_summary_rows = {};
anova_rows = {};
corr_rows = {};

for c = 1:numel(target_channels)
    ch = target_channels{c};

    for w = 1:numel(win_labels)
        wl = win_labels{w};

        metric_list = { ...
            [ch '_diff_avg_' wl],    'Average'; ...
            [ch '_diff_posmax_' wl], 'PosMax'};

        for m = 1:size(metric_list,1)
            diff_var = metric_list{m,1};
            metric_folder = metric_list{m,2};
            metric_name = [metric_folder 'Diff_' wl];

            x_all = results.(diff_var);

            for split_method = 1:2
                if split_method == 1
                    split_name = 'half_split_50_50';
                    grp = make_group_half(x_all);
                else
                    split_name = 'extreme_split_30_30';
                    grp = make_group_30_30(x_all);
                end

                group_summary_rows(end+1,:) = {ch, wl, metric_name, split_name, sum(grp==1), sum(grp==2)}; %#ok<AGROW>

                % ===== 2×3 mixed ANOVA =====
                valid_anova = ~isnan(grp) & ~isnan(results.low_correct_rate) & ~isnan(results.mid_correct_rate) & ~isnan(results.high_correct_rate);

                if sum(valid_anova) >= 6 && numel(unique(grp(valid_anova))) == 2
                    anova_tbl = table( ...
                        results.subject_id(valid_anova), ...
                        categorical(grp(valid_anova), [1 2], {'LowGroup','HighGroup'}), ...
                        results.low_correct_rate(valid_anova), ...
                        results.mid_correct_rate(valid_anova), ...
                        results.high_correct_rate(valid_anova), ...
                        'VariableNames', {'subject_id','Group','Low','Mid','High'});

                    within = table(categorical({'Low';'Mid';'High'}), 'VariableNames', {'Amount'});

                    try
                        rm = fitrm(anova_tbl, 'Low-High ~ Group', 'WithinDesign', within);
                        ranovatbl = ranova(rm, 'WithinModel', 'Amount');

                        for rr = 1:height(ranovatbl)
                            rowname = string(ranovatbl.Properties.RowNames{rr});
                            if ismember(rowname, ["(Intercept):Amount","Group","Group:Amount"])
                                anova_rows(end+1,:) = {ch, wl, metric_name, split_name, rowname, ...
                                    safe_get(ranovatbl,'F',rr), safe_get(ranovatbl,'pValue',rr), safe_get(ranovatbl,'DF',rr), safe_get(ranovatbl,'DFDen',rr)}; %#ok<AGROW>
                            end
                        end
                    catch ME
                        warning('%s | %s | %s | %s 的ANOVA失败：%s', ch, wl, metric_name, split_name, ME.message);
                    end
                end

                % ===== 分组行为图（6列：低组低中高，高组低中高）=====
                make_grouped_behavior_plot( ...
                    results.low_correct_rate, results.mid_correct_rate, results.high_correct_rate, grp, ...
                    sprintf('%s | %s | %s | 行为图', ch, wl, metric_name), ...
                    fullfile(dir_behgroup, wl, metric_folder, split_name, sprintf('%s__BehaviorGrouped.png', ch)), ...
                    color_low, color_mid, color_high, color_mean, offset_mean);

                % ===== 组内相关：低组一张、高组一张 =====
                y_total = results.total_correct_rate_lowMidHigh;

                for g = 1:2
                    if g == 1
                        gname = 'LowGroup';
                    else
                        gname = 'HighGroup';
                    end

                    valid_corr = grp == g & ~isnan(x_all) & ~isnan(y_total);

                    if sum(valid_corr) >= 3
                        x = x_all(valid_corr);
                        y = y_total(valid_corr);

                        [pearson_r, pearson_p] = corr(x, y, 'type', 'Pearson', 'rows', 'complete');
                        [spearman_r, spearman_p] = corr(x, y, 'type', 'Spearman', 'rows', 'complete');

                        corr_rows(end+1,:) = {ch, wl, metric_name, split_name, gname, sum(valid_corr), ...
                            pearson_r, pearson_p, spearman_r, spearman_p}; %#ok<AGROW>

                        plot_group_corr_with_ci_multiline( ...
                            x, y, ...
                            ch, wl, metric_name, gname, ...
                            '高-低脑电差值', ...
                            '总F（正确）比例（低+中+高） (%)', ...
                            spearman_r, spearman_p, pearson_r, pearson_p, sum(valid_corr), ...
                            fullfile(dir_corr, wl, metric_folder, split_name, gname, sprintf('%s__Corr.png', ch)));
                    else
                        corr_rows(end+1,:) = {ch, wl, metric_name, split_name, gname, sum(valid_corr), ...
                            NaN, NaN, NaN, NaN}; %#ok<AGROW>
                    end
                end
            end
        end
    end
end

%% 保存分组摘要
group_summary_tbl = cell2table(group_summary_rows, ...
    'VariableNames', {'Channel','Window','Metric','SplitMethod','N_LowGroup','N_HighGroup'});
group_summary_file = fullfile(dir_anova, 'group_summary.xlsx');
writetable(group_summary_tbl, group_summary_file, 'Sheet', 'group_summary');

%% 保存 ANOVA 结果
anova_tbl_all = cell2table(anova_rows, ...
    'VariableNames', {'Channel','Window','Metric','SplitMethod','Effect','F','pValue','DF','DFDen'});
anova_file = fullfile(dir_anova, 'mixed_anova_results.xlsx');
writetable(anova_tbl_all, anova_file, 'Sheet', 'mixed_anova');

%% 保存相关结果
corr_tbl = cell2table(corr_rows, ...
    'VariableNames', {'Channel','Window','Metric','SplitMethod','Group','n', ...
                      'Pearson_r','Pearson_p','Spearman_r','Spearman_p'});
corr_file = fullfile(dir_anova, 'grouped_correlation_summary.xlsx');
writetable(corr_tbl, corr_file, 'Sheet', 'grouped_correlation');

%% 保存说明
txt_file = fullfile(result_dir, 'README_results.txt');
fid = fopen(txt_file, 'w', 'n', 'UTF-8');
if fid ~= -1
    fprintf(fid, '老师最终分组分析版结果文件夹（含逐被试bin检查、修图、分层子文件夹）\n\n');
    fprintf(fid, '被试名单文件：%s\n', list_file);
    fprintf(fid, '结果总文件夹：%s\n\n', result_dir);

    fprintf(fid, '脑电阶段：Prediction\n');
    fprintf(fid, '电极自动按每个被试自己的ERP标签查找：Fz, FCz, Cz, CPz, Pz, POz, Oz\n');
    fprintf(fid, 'Prediction bin 从每个被试自己的 sXXX_prediction.erp 的 bindescr 自动检查\n');
    fprintf(fid, 'Response bin 从每个被试自己的 response_eventlist.txt 头部自动检查\n\n');

    fprintf(fid, '时间窗：320-500, 350-500, 380-500\n');
    fprintf(fid, '脑电指标：平均值、正向最大值(max)\n');
    fprintf(fid, '脑电差值：高金额 - 低金额\n');
    fprintf(fid, '行为指标：F（正确）比例\n');
    fprintf(fid, '总行为指标：总F（正确）比例（低+中+高）\n\n');

    fprintf(fid, '分组方式：\n');
    fprintf(fid, '1) 50/50 对半分\n');
    fprintf(fid, '2) 前后30%%\n\n');

    fprintf(fid, '统计：\n');
    fprintf(fid, '1) 行为整体主效应（1×3 重复测量 ANOVA）\n');
    fprintf(fid, '2) 每个脑电变量分别做 2(group) × 3(amount) 混合设计 ANOVA\n');
    fprintf(fid, '3) 每个脑电变量分组后，在高组/低组内分别做相关\n\n');

    fprintf(fid, '绘图修正：\n');
    fprintf(fid, '1) 相关图标题三行显示，Spearman 在前\n');
    fprintf(fid, '2) 脑电图均值±SE颜色改为深绿色，横坐标偏移0.18\n');
    fprintf(fid, '3) 所有图按时间窗/指标/分组法/组别分层存放\n\n');

    fprintf(fid, '主要输出：\n');
    fprintf(fid, '1) %s\n', subject_level_file);
    fprintf(fid, '2) %s\n', spss_file);
    fprintf(fid, '3) %s\n', bin_check_file);
    fprintf(fid, '4) %s\n', behavior_main_effect_file);
    fprintf(fid, '5) %s\n', group_summary_file);
    fprintf(fid, '6) %s\n', anova_file);
    fprintf(fid, '7) %s\n', corr_file);
    fprintf(fid, '8) 本说明：%s\n', txt_file);
    fclose(fid);
end

fprintf('\n全部完成。\n');
fprintf('结果总文件夹：%s\n', result_dir);
fprintf('被试级结果：%s\n', subject_level_file);
fprintf('SPSS总表：%s\n', spss_file);
fprintf('bin检查表：%s\n', bin_check_file);
fprintf('行为主效应：%s\n', behavior_main_effect_file);
fprintf('分组摘要：%s\n', group_summary_file);
fprintf('混合ANOVA：%s\n', anova_file);
fprintf('分组相关汇总：%s\n', corr_file);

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

function resp_map = parse_eventlist_header_bin_map(filename)
    txt = fileread(filename);
    lines = regexp(txt, '\r\n|\n|\r', 'split');

    resp_map = containers.Map('KeyType','double','ValueType','char');

    for ii = 1:numel(lines)
        line = strtrim(lines{ii});
        if startsWith(line, 'bin ')
            tok = regexp(line, '^bin\s+(\d+),\s*#\s*\d+,\s*(.+)$', 'tokens', 'once');
            if ~isempty(tok)
                b = str2double(tok{1});
                desc = strtrim(tok{2});
                resp_map(b) = desc;
            end
        end
    end
end

function desc = get_bin_desc(resp_map, b)
    if isKey(resp_map, b)
        desc = string(resp_map(b));
    else
        desc = "";
    end
end

function plot_condition_scatter_with_mean_se_color_offset(x1, x2, x3, labels, ttl, ylab, c1, c2, c3, cmean, offset_mean, save_file)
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

        errorbar(k + offset_mean, mu, se, 'Color', cmean, 'LineWidth', 1.8, 'CapSize', 10);
        scatter(k + offset_mean, mu, 70, 'd', 'filled', 'MarkerFaceColor', cmean, 'MarkerEdgeColor', cmean);
    end

    xlim([0.5 3.75]);
    xticks(1:3);
    xticklabels(labels);
    ylabel(ylab);
    title(ttl, 'Interpreter', 'none');
    grid on;

    saveas(fig, save_file);
    close(fig);
end

function plot_behavior_scatter_with_offset(x1, x2, x3, labels, ttl, ylab, c1, c2, c3, cmean, offset_mean, save_file)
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

        errorbar(k + offset_mean, mu, se, 'Color', cmean, 'LineWidth', 1.8, 'CapSize', 10);
        scatter(k + offset_mean, mu, 70, 'd', 'filled', 'MarkerFaceColor', cmean, 'MarkerEdgeColor', cmean);
    end

    xlim([0.5 3.75]);
    xticks(1:3);
    xticklabels(labels);
    ylabel(ylab);
    title(ttl, 'Interpreter', 'none');
    grid on;

    saveas(fig, save_file);
    close(fig);
end

function grp = make_group_half(x)
    grp = nan(size(x));
    valid = ~isnan(x);
    xv = x(valid);
    [~, ord] = sort(xv);
    n = numel(xv);
    cut = floor(n/2);

    tmp = nan(n,1);
    tmp(ord(1:cut)) = 1;           % LowGroup
    tmp(ord(cut+1:end)) = 2;       % HighGroup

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

function out = safe_get(tbl, varname, rr)
    if ismember(varname, tbl.Properties.VariableNames)
        out = tbl{rr, varname};
    else
        out = NaN;
    end
end

function make_grouped_behavior_plot(low_rate, mid_rate, high_rate, grp, ttl, save_file, c1, c2, c3, cmean, offset_mean)
    fig = figure('Visible','off','Color','w'); hold on;

    % 位置：低组 1/2/3，高组 5/6/7
    positions = [1 2 3 5 6 7];
    data_cells = { ...
        low_rate(grp==1), mid_rate(grp==1), high_rate(grp==1), ...
        low_rate(grp==2), mid_rate(grp==2), high_rate(grp==2)};

    colors = {c1,c2,c3,c1,c2,c3};

    allv = [low_rate(:); mid_rate(:); high_rate(:)];
    ymax = max(allv, [], 'omitnan');
    if isempty(ymax) || isnan(ymax), ymax = 100; end

    for i = 1:6
        y = data_cells{i};
        y = y(~isnan(y));
        if isempty(y)
            continue;
        end

        jitter = (rand(size(y)) - 0.5) * 0.18;
        scatter(positions(i) + jitter, y, 24, 'filled', 'MarkerFaceColor', colors{i}, 'MarkerEdgeColor', colors{i});

        mu = mean(y, 'omitnan');
        se = std(y, 'omitnan') / sqrt(sum(~isnan(y)));
        errorbar(positions(i) + offset_mean, mu, se, 'Color', cmean, 'LineWidth', 1.8, 'CapSize', 10);
        scatter(positions(i) + offset_mean, mu, 65, 'd', 'filled', 'MarkerFaceColor', cmean, 'MarkerEdgeColor', cmean);
    end

    xlim([0 8]);
    xticks([1 2 3 5 6 7]);
    xticklabels({'低','中','高','低','中','高'});
    ylabel('F（正确）比例 (%)');
    title(ttl, 'Interpreter', 'none');
    grid on;

    text(2, ymax + 3, '低组', 'HorizontalAlignment', 'center');
    text(6, ymax + 3, '高组', 'HorizontalAlignment', 'center');

    saveas(fig, save_file);
    close(fig);
end

function plot_group_corr_with_ci_multiline(x, y, ch, wl, metric_name, gname, xlab, ylab, spearman_r, spearman_p, pearson_r, pearson_p, n, save_file)
    fig = figure('Visible','off','Color','w'); hold on;
    scatter(x, y, 38, 'filled');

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

    xlabel(xlab, 'Interpreter', 'none');
    ylabel(ylab, 'Interpreter', 'none');

    title_str = sprintf('%s | %s | %s | %s\nSpearman rho=%.4f, p=%.4f\nPearson r=%.4f, p=%.4f, n=%d', ...
        ch, strrep(wl,'_','-'), metric_name, gname, ...
        spearman_r, spearman_p, pearson_r, pearson_p, n);

    title(title_str, 'Interpreter', 'none');
    grid on;

    saveas(fig, save_file);
    close(fig);
end
%% ========== 8) 单独整理显著结果到新文件夹 ==========
dir_sig = fullfile(result_dir, '08_significant_results');
if ~exist(dir_sig, 'dir')
    mkdir(dir_sig);
end

dir_sig_corrplots = fullfile(dir_sig, 'significant_correlation_plots');
dir_sig_behplots  = fullfile(dir_sig, 'significant_grouped_behavior_plots');
if ~exist(dir_sig_corrplots, 'dir'); mkdir(dir_sig_corrplots); end
if ~exist(dir_sig_behplots,  'dir'); mkdir(dir_sig_behplots);  end

% ---------- A. 显著 ANOVA ----------
% 说明：
% 1) Amount 主效应几乎全部显著，单独放一个sheet
% 2) 更关键的是 Group 主效应 和 Group×Amount 交互，单独放一个sheet

sig_amount_idx = strcmp(anova_tbl_all.Effect, '(Intercept):Amount') & anova_tbl_all.pValue < 0.05;
sig_group_idx  = strcmp(anova_tbl_all.Effect, 'Group') & anova_tbl_all.pValue < 0.05;
sig_inter_idx  = strcmp(anova_tbl_all.Effect, 'Group:Amount') & anova_tbl_all.pValue < 0.05;

sig_amount_tbl = anova_tbl_all(sig_amount_idx, :);
sig_group_tbl  = anova_tbl_all(sig_group_idx,  :);
sig_inter_tbl  = anova_tbl_all(sig_inter_idx,  :);
sig_key_anova_tbl = [sig_group_tbl; sig_inter_tbl];

sig_anova_file = fullfile(dir_sig, 'significant_mixed_anova.xlsx');
if ~isempty(sig_amount_tbl)
    writetable(sig_amount_tbl, sig_anova_file, 'Sheet', 'Amount_main_effect');
end
if ~isempty(sig_group_tbl)
    writetable(sig_group_tbl, sig_anova_file, 'Sheet', 'Group_main_effect');
end
if ~isempty(sig_inter_tbl)
    writetable(sig_inter_tbl, sig_anova_file, 'Sheet', 'GroupXAmount');
end
if ~isempty(sig_key_anova_tbl)
    writetable(sig_key_anova_tbl, sig_anova_file, 'Sheet', 'Key_effects_all');
end

% ---------- B. 显著相关 ----------
sig_corr_idx = corr_tbl.Pearson_p < 0.05 | corr_tbl.Spearman_p < 0.05;
sig_corr_tbl = corr_tbl(sig_corr_idx, :);

sig_corr_file = fullfile(dir_sig, 'significant_correlations.xlsx');
if ~isempty(sig_corr_tbl)
    writetable(sig_corr_tbl, sig_corr_file, 'Sheet', 'significant_correlations');
end

% ---------- C. 复制显著相关图 ----------
for iSig = 1:height(sig_corr_tbl)
    ch         = char(sig_corr_tbl.Channel(iSig));
    wl         = char(sig_corr_tbl.Window(iSig));
    metricname = char(sig_corr_tbl.Metric(iSig));
    split_name = char(sig_corr_tbl.SplitMethod(iSig));
    gname      = char(sig_corr_tbl.Group(iSig));

    if contains(metricname, 'Average')
        metric_folder = 'Average';
    else
        metric_folder = 'PosMax';
    end

    src_corr_plot = fullfile(dir_corr, wl, metric_folder, split_name, gname, sprintf('%s__Corr.png', ch));
    if exist(src_corr_plot, 'file')
        dst_corr_plot = fullfile(dir_sig_corrplots, ...
            sprintf('%s__%s__%s__%s__%s.png', ch, wl, metric_folder, split_name, gname));
        copyfile(src_corr_plot, dst_corr_plot);
    end
end

% ---------- D. 复制显著 Group / Group×Amount 对应的分组行为图 ----------
for iSig = 1:height(sig_key_anova_tbl)
    ch         = char(sig_key_anova_tbl.Channel(iSig));
    wl         = char(sig_key_anova_tbl.Window(iSig));
    metricname = char(sig_key_anova_tbl.Metric(iSig));
    split_name = char(sig_key_anova_tbl.SplitMethod(iSig));
    effectname = char(sig_key_anova_tbl.Effect(iSig));

    if contains(metricname, 'Average')
        metric_folder = 'Average';
    else
        metric_folder = 'PosMax';
    end

    src_beh_plot = fullfile(dir_behgroup, wl, metric_folder, split_name, sprintf('%s__BehaviorGrouped.png', ch));
    if exist(src_beh_plot, 'file')
        dst_beh_plot = fullfile(dir_sig_behplots, ...
            sprintf('%s__%s__%s__%s__%s.png', ch, wl, metric_folder, split_name, strrep(effectname, ':', '_')));
        copyfile(src_beh_plot, dst_beh_plot);
    end
end

% ---------- E. 写一个说明文件 ----------
sig_readme = fullfile(dir_sig, 'README_significant_results.txt');
fid = fopen(sig_readme, 'w', 'n', 'UTF-8');
if fid ~= -1
    fprintf(fid, '08_significant_results 文件夹说明\n\n');
    fprintf(fid, '1) significant_mixed_anova.xlsx\n');
    fprintf(fid, '   - Amount_main_effect: 显著的 Amount 主效应\n');
    fprintf(fid, '   - Group_main_effect: 显著的 Group 主效应\n');
    fprintf(fid, '   - GroupXAmount: 显著的 Group × Amount 交互\n');
    fprintf(fid, '   - Key_effects_all: Group 主效应 + Group×Amount 交互合并表\n\n');

    fprintf(fid, '2) significant_correlations.xlsx\n');
    fprintf(fid, '   - Pearson 或 Spearman 任一显著的相关结果\n\n');

    fprintf(fid, '3) significant_correlation_plots\n');
    fprintf(fid, '   - 复制出的显著相关图\n\n');

    fprintf(fid, '4) significant_grouped_behavior_plots\n');
    fprintf(fid, '   - 对应显著 Group / Group×Amount 的分组行为图\n\n');

    fprintf(fid, '说明：\n');
    fprintf(fid, 'Amount 主效应在本分析中大量显著，因此单独存放；\n');
    fprintf(fid, '老师通常更关心 Group 主效应、Group×Amount 交互，以及显著相关。\n');
    fclose(fid);
end

fprintf('\n显著结果已单独整理：%s\n', dir_sig);