%% 老师任务：Prediction阶段 PZ(46) 320-500ms 高金额-低金额，与高金额下J键比例做相关
clear; clc;

%% ========= 只改这里 =========
root_path = 'I:\output';   % 改成你的output总文件夹
time_win = [320 500];      % 时间窗
pz_idx = 46;               % 你已确认 PZ 在46
low_bin_prediction  = 1;   % prediction: 低金额
high_bin_prediction = 3;   % prediction: 高金额
high_correct_bin_response = 5; % response_eventlist: 高正确 = F
high_error_bin_response   = 6; % response_eventlist: 高错误 = J
%% ===========================

% 检查ERPLAB
if exist('pop_loaderp', 'file') ~= 2
    error('没有找到 pop_loaderp。请先打开 EEGLAB / ERPLAB。');
end

% 找所有被试文件夹
subj_folders = dir(fullfile(root_path, 's*'));
subj_folders = subj_folders([subj_folders.isdir]);

if isempty(subj_folders)
    error('在 %s 下没有找到被试文件夹。', root_path);
end

% 结果表
results = table( ...
    strings(numel(subj_folders),1), ...
    nan(numel(subj_folders),1), ...
    nan(numel(subj_folders),1), ...
    nan(numel(subj_folders),1), ...
    nan(numel(subj_folders),1), ...
    nan(numel(subj_folders),1), ...
    nan(numel(subj_folders),1), ...
    'VariableNames', { ...
    'subject_id', ...
    'PZ_low_320_500', ...
    'PZ_high_320_500', ...
    'PZ_high_minus_low', ...
    'high_F_count', ...
    'high_J_count', ...
    'high_J_rate'});

fprintf('共找到 %d 个被试文件夹。\n\n', numel(subj_folders));

for i = 1:numel(subj_folders)
    subj_id   = subj_folders(i).name;
    subj_path = fullfile(root_path, subj_id);

    fprintf('======== 正在处理 %s ========\n', subj_id);

    %% ---------- 1) 读取 prediction ERP ----------
    erp_file = fullfile(subj_path, [subj_id '_prediction.erp']);
    if ~exist(erp_file, 'file')
        warning('%s 缺少 prediction ERP 文件', subj_id);
        continue;
    end

    try
        ERP = pop_loaderp('filename', erp_file);
    catch ME
        warning('%s 的 prediction ERP 读取失败: %s', subj_id, ME.message);
        continue;
    end

    % 检查PZ通道索引是否越界
    if pz_idx > size(ERP.bindata,1)
        warning('%s 的ERP通道数不足，PZ=46超出范围。', subj_id);
        continue;
    end

    % 检查时间窗
    time_idx = find(ERP.times >= time_win(1) & ERP.times <= time_win(2));
    if isempty(time_idx)
        warning('%s 的ERP里没有 [%d %d] ms 时间窗。', subj_id, time_win(1), time_win(2));
        continue;
    end

    % 提取PZ在低金额/高金额下的平均波幅
    try
        low_data  = squeeze(ERP.bindata(pz_idx, time_idx, low_bin_prediction));
        high_data = squeeze(ERP.bindata(pz_idx, time_idx, high_bin_prediction));
    catch
        warning('%s prediction bin 提取失败。', subj_id);
        continue;
    end

    PZ_low  = mean(low_data,  'omitnan');
    PZ_high = mean(high_data, 'omitnan');
    PZ_diff = PZ_high - PZ_low;

    %% ---------- 2) 读取 response_eventlist.txt ----------
    resp_file = fullfile(subj_path, 'response_eventlist.txt');
    if ~exist(resp_file, 'file')
        warning('%s 缺少 response_eventlist.txt', subj_id);

        results.subject_id(i)        = string(subj_id);
        results.PZ_low_320_500(i)    = PZ_low;
        results.PZ_high_320_500(i)   = PZ_high;
        results.PZ_high_minus_low(i) = PZ_diff;
        continue;
    end

    try
        bin_vec = parse_eventlist_bins(resp_file);
    catch ME
        warning('%s 的 response_eventlist.txt 解析失败: %s', subj_id, ME.message);

        results.subject_id(i)        = string(subj_id);
        results.PZ_low_320_500(i)    = PZ_low;
        results.PZ_high_320_500(i)   = PZ_high;
        results.PZ_high_minus_low(i) = PZ_diff;
        continue;
    end

    % 高金额下：bin5=高正确(F), bin6=高错误(J)
    high_F_count = sum(bin_vec == high_correct_bin_response);
    high_J_count = sum(bin_vec == high_error_bin_response);
    high_total   = high_F_count + high_J_count;

    if high_total > 0
        high_J_rate = high_J_count / high_total * 100;
    else
        high_J_rate = NaN;
    end

    %% ---------- 3) 保存 ----------
    results.subject_id(i)        = string(subj_id);
    results.PZ_low_320_500(i)    = PZ_low;
    results.PZ_high_320_500(i)   = PZ_high;
    results.PZ_high_minus_low(i) = PZ_diff;
    results.high_F_count(i)      = high_F_count;
    results.high_J_count(i)      = high_J_count;
    results.high_J_rate(i)       = high_J_rate;

    fprintf('%s | PZ低=%.3f | PZ高=%.3f | 高-低=%.3f | 高F=%d | 高J=%d | 高J比例=%.2f%%\n\n', ...
        subj_id, PZ_low, PZ_high, PZ_diff, high_F_count, high_J_count, high_J_rate);
end

%% ---------- 4) 删除空行 ----------
valid_subject = results.subject_id ~= "";
results = results(valid_subject, :);

%% ---------- 5) 导出Excel ----------
excel_file = fullfile(root_path, 'prediction_PZ_320_500_高减低_高金额J比例_相关.xlsx');
writetable(results, excel_file);
fprintf('\n结果表已保存到：\n%s\n', excel_file);

%% ---------- 6) 做相关 ----------
valid_corr = ~isnan(results.PZ_high_minus_low) & ~isnan(results.high_J_rate);

if sum(valid_corr) >= 3
    [r,p] = corr(results.PZ_high_minus_low(valid_corr), results.high_J_rate(valid_corr), ...
        'type', 'Pearson', 'rows', 'complete');

    fprintf('\n相关结果：Prediction PZ(320-500ms)高减低 vs 高金额J比例\n');
    fprintf('r = %.4f, p = %.4f, n = %d\n', r, p, sum(valid_corr));

    fig = figure('Color', 'w');
    scatter(results.PZ_high_minus_low(valid_corr), results.high_J_rate(valid_corr), 40, 'filled');
    xlabel('Prediction PZ 320-500ms: 高金额 - 低金额');
    ylabel('高金额下 J 键比例 (%)');
    title(sprintf('r = %.4f, p = %.4f, n = %d', r, p, sum(valid_corr)));
    grid on;

    fig_file = fullfile(root_path, 'Corr_PredictionPZ320_500_highMinusLow_vs_highJrate.png');
    saveas(fig, fig_file);
    fprintf('相关散点图已保存到：\n%s\n', fig_file);
else
    fprintf('\n有效被试数不足，无法做相关。\n');
end

%% ---------- 7) 保存文字总结 ----------
txt_file = fullfile(root_path, 'prediction_PZ_320_500_相关结果总结.txt');
fid = fopen(txt_file, 'w', 'n', 'UTF-8');
if fid ~= -1
    fprintf(fid, '老师任务结果：Prediction阶段 PZ(46) 320-500ms 高金额-低金额，与高金额J键比例做相关\n\n');
    fprintf(fid, '说明：\n');
    fprintf(fid, '1. prediction: bin1=低金额, bin3=高金额\n');
    fprintf(fid, '2. response_eventlist: bin5=高正确(F), bin6=高错误(J)\n');
    fprintf(fid, '3. J比例 = 高错误 / (高正确 + 高错误) * 100\n\n');
    fprintf(fid, '结果表：%s\n\n', excel_file);

    if exist('r', 'var')
        fprintf(fid, '相关结果：\n');
        fprintf(fid, 'r = %.6f\n', r);
        fprintf(fid, 'p = %.6f\n', p);
        fprintf(fid, 'n = %d\n', sum(valid_corr));
    else
        fprintf(fid, '相关未成功计算（有效被试数不足）。\n');
    end
    fclose(fid);
end

fprintf('\n全部完成。\n');
fprintf('Excel：%s\n', excel_file);
fprintf('文字总结：%s\n', txt_file);

%% ===================== 局部函数 =====================
function bin_vec = parse_eventlist_bins(filename)
% 只解析 eventlist 文件最后一列 [ x ] 中的 bin 号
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