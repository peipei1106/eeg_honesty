%% Outcome锁时：重建 1元 / 2元 / 3元 的 正确(F) / 错误(J) 两张图
%% 思路：
%% 1) 被试范围按 I:\output\outcome_erp_list_50.txt
%% 2) 不再直接用 outcome 的 12 个 bin 当作 1/2/3 元
%% 3) 改为逐被试读取 outcome_eventlist.txt：
%%    - 找 Outcome 高金额事件：203/209=正确，206/212=错误
%%    - 往前回溯最近一个金额码
%%    - 若最近金额码是 71/72/73，则分别归为 1元/2元/3元
%% 4) 逐被试从对应 .set 中提取这些 epoch，先做被试内平均
%% 5) 再做 group grand average 和 SEM
%% 6) 输出两张图：
%%    - 1元/2元/3元正确
%%    - 1元/2元/3元错误
%% 7) 并输出被试 trial 数汇总表，方便老师核查

clear; clc;

%% ========= 路径 =========
root_path = 'I:\output';
list_file = fullfile(root_path, 'outcome_erp_list_50.txt');
result_dir = fullfile(root_path, 'outcome_1_2_3yuan_fromEventlist_v1');
%% =======================

%% 参数
target_channels = {'Fz','FCz','Cz','CPz','Pz','POz','Oz'};
plot_toi = [-200 1000];   % 作图时间范围

% 金额码（正式目标金额）
code_1yuan = 71;
code_2yuan = 72;
code_3yuan = 73;
target_money_codes = [71 72 73];

% 为了回溯“最近一个金额码”时不跨试次，列出所有可能的钱码（含正式 + 可能的掩蔽）
% 正式低：81 82 83；正式中：51 52 53；正式高：71 72 73
% 可能掩蔽中/高：41 42 43, 61 62 63
all_money_codes_stop = [41 42 43 51 52 53 61 62 63 71 72 73 81 82 83];

% Outcome 高金额事件码
outcome_correct_codes = [203 209];   % 高金额正确（正/反面）
outcome_error_codes   = [206 212];   % 高金额错误（正/反面）
outcome_target_codes  = [outcome_correct_codes outcome_error_codes];

cond_names = { ...
    '1yuan_correct', '2yuan_correct', '3yuan_correct', ...
    '1yuan_error',   '2yuan_error',   '3yuan_error'};

cond_labels_correct = {'1元正确', '2元正确', '3元正确'};
cond_labels_error   = {'1元错误', '2元错误', '3元错误'};

% 颜色：1元黑，2元红，3元蓝
cond_colors = {
    [0 0 0], ...
    [1 0 0], ...
    [0 0 1]};

%% 环境检查
if exist('pop_loadset', 'file') ~= 2
    error('没有找到 pop_loadset。请先运行 eeglab，再运行本脚本。');
end
if ~exist(list_file, 'file')
    error('名单文件不存在：%s', list_file);
end

%% 创建结果文件夹
if ~exist(result_dir, 'dir'); mkdir(result_dir); end
dir_tables = fullfile(result_dir, '01_tables');
dir_figs   = fullfile(result_dir, '02_figures');
for d = {dir_tables, dir_figs}
    if ~exist(d{1}, 'dir'); mkdir(d{1}); end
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

n_list = numel(raw_lines);
fprintf('名单条数：%d\n', n_list);

%% 预分配
subject_rows = {};
subject_erps = cell(n_list, 1);   % 每个被试：6 x nChan x nTime
times_common = [];
n_chan = numel(target_channels);

%% 主循环
for i = 1:n_list
    raw_erp_path = strtrim(raw_lines{i});
    erp_file = resolve_erp_path(raw_erp_path, root_path);

    subj_id = extract_subject_id_from_text(raw_erp_path);
    if subj_id == ""
        subj_id = extract_subject_id_from_text(erp_file);
    end

    fprintf('\n======== 正在处理 %s (%d/%d) ========\n', subj_id, i, n_list);

    if subj_id == ""
        warning('无法识别被试编号：%s', raw_erp_path);
        subject_rows(end+1,:) = make_subject_row("", "", "", false, false, false, nan(1,6), false, false); %#ok<AGROW>
        continue;
    end

    if isempty(erp_file) || ~exist(erp_file, 'file')
        warning('%s 的 outcome.erp 路径无效：%s', subj_id, raw_erp_path);
        subject_rows(end+1,:) = make_subject_row(subj_id, "", "", false, false, false, nan(1,6), false, false); %#ok<AGROW>
        continue;
    end

    subj_path = fileparts(erp_file);
    outcome_eventlist_file = fullfile(subj_path, 'outcome_eventlist.txt');

    if ~exist(outcome_eventlist_file, 'file')
        warning('%s 缺少 outcome_eventlist.txt', subj_id);
        subject_rows(end+1,:) = make_subject_row(subj_id, "", outcome_eventlist_file, false, false, false, nan(1,6), false, false); %#ok<AGROW>
        continue;
    end

    %% 解析 outcome_eventlist
    try
        [ev_rows, header_set_filename] = parse_eventlist_basic(outcome_eventlist_file);
        eventlist_ok = true;
    catch ME
        warning('%s 的 outcome_eventlist.txt 解析失败：%s', subj_id, ME.message);
        subject_rows(end+1,:) = make_subject_row(subj_id, "", outcome_eventlist_file, false, false, false, nan(1,6), false, false); %#ok<AGROW>
        continue;
    end

    %% 从 outcome_eventlist 回溯 1/2/3 元 + 正确/错误
    cond_epochs = extract_epochs_1_2_3_from_outcome_eventlist( ...
        ev_rows, all_money_codes_stop, target_money_codes, ...
        outcome_correct_codes, outcome_error_codes);

    cond_counts = cellfun(@numel, cond_epochs);

    % 标记：三条正确线 / 三条错误线是否都齐
    correct_all3 = all(cond_counts(1:3) > 0);
    error_all3   = all(cond_counts(4:6) > 0);

    fprintf('trial数 | 1C=%d 2C=%d 3C=%d | 1E=%d 2E=%d 3E=%d\n', cond_counts);

    %% 找对应 .set
    set_file = resolve_subject_set_file(subj_path, subj_id, header_set_filename);

    if isempty(set_file) || ~exist(set_file, 'file')
        warning('%s 找不到可用的 .set 文件', subj_id);
        subject_rows(end+1,:) = make_subject_row(subj_id, set_file, outcome_eventlist_file, true, false, true, cond_counts, correct_all3, error_all3); %#ok<AGROW>
        continue;
    end

    %% 读取 .set
    try
        EEG = pop_loadset('filename', set_file);
        set_ok = true;
    catch ME
        warning('%s 的 .set 读取失败：%s', subj_id, ME.message);
        subject_rows(end+1,:) = make_subject_row(subj_id, set_file, outcome_eventlist_file, true, false, true, cond_counts, correct_all3, error_all3); %#ok<AGROW>
        continue;
    end

    %% 时间轴
    if isempty(times_common)
        times_common = EEG.times;
    else
        if numel(EEG.times) ~= numel(times_common) || any(abs(double(EEG.times(:) - times_common(:))) > 1e-6)
            warning('%s 的时间轴与前面被试不一致，跳过该被试。', subj_id);
            subject_rows(end+1,:) = make_subject_row(subj_id, set_file, outcome_eventlist_file, true, false, true, cond_counts, correct_all3, error_all3); %#ok<AGROW>
            continue;
        end
    end

    %% 找电极索引
    chan_idx = nan(1, n_chan);
    for c = 1:n_chan
        chan_idx(c) = find_channel_index_in_set(EEG, target_channels{c});
    end
    channels_ok = all(~isnan(chan_idx));

    if ~channels_ok
        warning('%s 有目标电极未找到。', subj_id);
    end

    %% 提取 6 个条件的被试平均 ERP：6 x nChan x nTime
    subj_cond_erp = nan(6, n_chan, numel(times_common));

    if channels_ok
        for cond = 1:6
            ep = unique(cond_epochs{cond});
            ep = ep(ep >= 1 & ep <= EEG.trials);

            if isempty(ep)
                continue;
            end

            for c = 1:n_chan
                this_data = double(EEG.data(chan_idx(c), :, ep));   % 1 x T x epochs
                this_data = squeeze(this_data);                     % T x epochs 或 T x 1

                if isvector(this_data)
                    this_mean = this_data(:)';
                else
                    this_mean = mean(this_data, 2, 'omitnan')';
                end

                subj_cond_erp(cond, c, :) = this_mean;
            end
        end
    end

    subject_erps{i} = subj_cond_erp;
    subject_rows(end+1,:) = make_subject_row(subj_id, set_file, outcome_eventlist_file, true, set_ok && channels_ok, true, cond_counts, correct_all3, error_all3); %#ok<AGROW>
end

%% 生成汇总表
subject_tbl = cell2table(subject_rows, ...
    'VariableNames', {'subject_id','set_file','outcome_eventlist_file', ...
    'eventlist_ok','set_and_channels_ok','reconstructed_ok', ...
    'n_1yuan_correct','n_2yuan_correct','n_3yuan_correct', ...
    'n_1yuan_error','n_2yuan_error','n_3yuan_error', ...
    'correct_all3','error_all3'});

subject_tbl = sortrows(subject_tbl, 'subject_id');
writetable(subject_tbl, fullfile(dir_tables, 'subject_trial_counts_1_2_3yuan_outcome.xlsx'));

%% 把 cell 转成 4D 数组：N x 6 x Chan x Time
valid_subj_mask = ~cellfun(@isempty, subject_erps);
valid_idx = find(valid_subj_mask);

if isempty(valid_idx)
    error('没有成功提取到任何被试的 1/2/3 元条件 ERP。');
end

n_subj_valid = numel(valid_idx);
n_time = numel(times_common);
all_erps = nan(n_subj_valid, 6, n_chan, n_time);
valid_subject_ids = strings(n_subj_valid, 1);

for k = 1:n_subj_valid
    ii = valid_idx(k);
    all_erps(k, :, :, :) = subject_erps{ii};
    valid_subject_ids(k) = string(subject_tbl.subject_id(ii));
end

%% 为两张图选择被试
% 正确图：要求 1元正确 / 2元正确 / 3元正确 都有 trial，且 set+电极没问题
mask_correct = false(n_subj_valid, 1);
mask_error   = false(n_subj_valid, 1);

for k = 1:n_subj_valid
    sid = valid_subject_ids(k);
    row_idx = find(string(subject_tbl.subject_id) == sid, 1);

    if ~isempty(row_idx)
        mask_correct(k) = logical(subject_tbl.correct_all3(row_idx)) && logical(subject_tbl.set_and_channels_ok(row_idx));
        mask_error(k)   = logical(subject_tbl.error_all3(row_idx))   && logical(subject_tbl.set_and_channels_ok(row_idx));
    end
end

correct_subjects = valid_subject_ids(mask_correct);
error_subjects   = valid_subject_ids(mask_error);

correct_subj_tbl = table(correct_subjects, 'VariableNames', {'subject_id'});
error_subj_tbl   = table(error_subjects,   'VariableNames', {'subject_id'});

writetable(correct_subj_tbl, fullfile(dir_tables, 'included_subjects_correctFigure.xlsx'));
writetable(error_subj_tbl,   fullfile(dir_tables, 'included_subjects_errorFigure.xlsx'));

fprintf('\n正确图纳入人数：%d\n', sum(mask_correct));
fprintf('错误图纳入人数：%d\n', sum(mask_error));

if sum(mask_correct) < 2
    warning('正确图纳入人数少于2，图可能不稳定。');
end
if sum(mask_error) < 2
    warning('错误图纳入人数少于2，图可能不稳定。');
end

%% 计算 grand average + SEM
grand_correct = squeeze(all_erps(mask_correct, 1:3, :, :));  % N x 3 x Chan x Time
grand_error   = squeeze(all_erps(mask_error,   4:6, :, :));  % N x 3 x Chan x Time

% 若只有1个被试，补维度
if ndims(grand_correct) == 3
    grand_correct = reshape(grand_correct, 1, size(grand_correct,1), size(grand_correct,2), size(grand_correct,3));
end
if ndims(grand_error) == 3
    grand_error = reshape(grand_error, 1, size(grand_error,1), size(grand_error,2), size(grand_error,3));
end

%% 画图：1元/2元/3元 正确
if ~isempty(grand_correct)
    fig1 = plot_grand_erp_multichannel( ...
        grand_correct, times_common, target_channels, cond_labels_correct, cond_colors, ...
        plot_toi, sprintf('Outcome锁时 | 1元/2元/3元 | 正确(F) | n=%d', size(grand_correct,1)));
    saveas(fig1, fullfile(dir_figs, 'Outcome_1_2_3yuan_正确.png'));
    close(fig1);
end

%% 画图：1元/2元/3元 错误
if ~isempty(grand_error)
    fig2 = plot_grand_erp_multichannel( ...
        grand_error, times_common, target_channels, cond_labels_error, cond_colors, ...
        plot_toi, sprintf('Outcome锁时 | 1元/2元/3元 | 错误(J) | n=%d', size(grand_error,1)));
    saveas(fig2, fullfile(dir_figs, 'Outcome_1_2_3yuan_错误.png'));
    close(fig2);
end

%% 保存 grand 数据
save(fullfile(dir_tables, 'grand_erp_1_2_3yuan.mat'), ...
    'all_erps', 'valid_subject_ids', 'times_common', 'target_channels', ...
    'mask_correct', 'mask_error', 'cond_names');

%% README
readme_file = fullfile(result_dir, 'README_results.txt');
fid = fopen(readme_file, 'w', 'n', 'UTF-8');
if fid ~= -1
    fprintf(fid, 'Outcome锁时：重建 1元 / 2元 / 3元 的 正确(F) / 错误(J) Grand Average 图\n\n');
    fprintf(fid, '核心做法：\n');
    fprintf(fid, '1) 不直接把 outcome 的 12 个 bin 当成 1/2/3 元\n');
    fprintf(fid, '2) 逐被试读取 outcome_eventlist.txt\n');
    fprintf(fid, '3) 找到高金额 Outcome 事件（203/209=正确，206/212=错误）\n');
    fprintf(fid, '4) 往前回溯最近一个金额码\n');
    fprintf(fid, '5) 如果最近金额码是 71/72/73，则分别归为 1元/2元/3元\n');
    fprintf(fid, '6) 从对应 .set 中提取这些 epoch，先做被试平均，再做 group grand average\n\n');

    fprintf(fid, '输出文件：\n');
    fprintf(fid, '01_tables\\subject_trial_counts_1_2_3yuan_outcome.xlsx\n');
    fprintf(fid, '01_tables\\included_subjects_correctFigure.xlsx\n');
    fprintf(fid, '01_tables\\included_subjects_errorFigure.xlsx\n');
    fprintf(fid, '01_tables\\grand_erp_1_2_3yuan.mat\n');
    fprintf(fid, '02_figures\\Outcome_1_2_3yuan_正确.png\n');
    fprintf(fid, '02_figures\\Outcome_1_2_3yuan_错误.png\n');
    fclose(fid);
end

fprintf('\n全部完成。\n结果文件夹：%s\n', result_dir);

%% ========================= 局部函数 =========================

function row = make_subject_row(subj_id, set_file, eventlist_file, eventlist_ok, set_and_channels_ok, reconstructed_ok, cond_counts, correct_all3, error_all3)
    if numel(cond_counts) ~= 6
        cond_counts = nan(1,6);
    end
    row = {string(subj_id), string(set_file), string(eventlist_file), ...
        logical(eventlist_ok), logical(set_and_channels_ok), logical(reconstructed_ok), ...
        cond_counts(1), cond_counts(2), cond_counts(3), ...
        cond_counts(4), cond_counts(5), cond_counts(6), ...
        logical(correct_all3), logical(error_all3)};
end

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

    cand{end+1} = fullfile(root_path, raw_erp_file);  %#ok<AGROW>
    cand{end+1} = fullfile(parent_dir, raw_erp_file); %#ok<AGROW>

    for i = 1:numel(cand)
        if exist(cand{i}, 'file')
            erp_file = cand{i};
            return;
        end
    end
end

function subj_id = extract_subject_id_from_text(txt)
    subj_id = "";
    if isempty(txt); return; end
    txt = string(txt);
    tok = regexp(txt, '(s\d+)', 'tokens', 'once', 'ignorecase');
    if ~isempty(tok)
        subj_id = lower(string(tok{1}));
    end
end

function [rows, header_set_filename] = parse_eventlist_basic(filename)
    txt = fileread(filename);
    lines = regexp(txt, '\r\n|\n|\r', 'split');

    items = [];
    bepoch = [];
    ecode = [];
    onset = [];

    header_set_filename = "";

    for ii = 1:numel(lines)
        line = strtrim(lines{ii});
        if isempty(line)
            continue;
        end

        % 读取 header 中的 filename
        if startsWith(line, '#  filename', 'IgnoreCase', true)
            tokf = regexp(line, 'filename\.*\:\s*(.+)$', 'tokens', 'once', 'ignorecase');
            if ~isempty(tokf)
                header_set_filename = string(strtrim(tokf{1}));
            end
        end

        if startsWith(line, '#') || startsWith(lower(line), 'bin ')
            continue;
        end

        % 只抓前三列（item, bepoch, ecode）+ onset
        toks = regexp(line, '^\s*(\d+)\s+(\d+)\s+(\d+)\s+\S+\s+([-\d\.]+)', 'tokens', 'once');
        if isempty(toks)
            continue;
        end

        items(end+1,1)  = str2double(toks{1}); %#ok<AGROW>
        bepoch(end+1,1) = str2double(toks{2}); %#ok<AGROW>
        ecode(end+1,1)  = str2double(toks{3}); %#ok<AGROW>
        onset(end+1,1)  = str2double(toks{4}); %#ok<AGROW>
    end

    rows = table(items, bepoch, ecode, onset, 'VariableNames', {'item','bepoch','ecode','onset'});
end

function cond_epochs = extract_epochs_1_2_3_from_outcome_eventlist(ev_rows, all_money_codes_stop, target_money_codes, outcome_correct_codes, outcome_error_codes)
    % cond 1~6:
    % 1=1yuan_correct, 2=2yuan_correct, 3=3yuan_correct
    % 4=1yuan_error,   5=2yuan_error,   6=3yuan_error
    cond_epochs = cell(6,1);
    n = height(ev_rows);

    for i = 1:n
        code_now = ev_rows.ecode(i);
        epoch_now = ev_rows.bepoch(i);

        if epoch_now <= 0
            continue;
        end

        if ~ismember(code_now, [outcome_correct_codes outcome_error_codes])
            continue;
        end

        % 往前回溯最近一个“金额码”
        prev_money_code = NaN;
        for j = i-1:-1:1
            prev_code = ev_rows.ecode(j);
            if ismember(prev_code, all_money_codes_stop)
                prev_money_code = prev_code;
                break;
            end
        end

        % 只保留最近金额码明确是 71/72/73 的试次
        if ~ismember(prev_money_code, target_money_codes)
            continue;
        end

        if prev_money_code == 71
            money_idx = 1;
        elseif prev_money_code == 72
            money_idx = 2;
        elseif prev_money_code == 73
            money_idx = 3;
        else
            continue;
        end

        if ismember(code_now, outcome_correct_codes)
            cond_idx = money_idx;       % 1,2,3
        else
            cond_idx = money_idx + 3;   % 4,5,6
        end

        cond_epochs{cond_idx}(end+1,1) = epoch_now; %#ok<AGROW>
    end

    for c = 1:6
        cond_epochs{c} = unique(cond_epochs{c}, 'stable');
    end
end

function set_file = resolve_subject_set_file(subj_path, subj_id, header_set_filename)
    set_file = '';

    candidates = {};

    % 先用 eventlist header 里记录的源 set 文件名
    if strlength(header_set_filename) > 0
        candidates{end+1} = fullfile(subj_path, char(header_set_filename)); %#ok<AGROW>
    end

    % 常见命名优先级
    candidates{end+1} = fullfile(subj_path, [char(subj_id) '_prep.set']); %#ok<AGROW>
    candidates{end+1} = fullfile(subj_path, [char(subj_id) '_outcome_clean.set']); %#ok<AGROW>
    candidates{end+1} = fullfile(subj_path, [char(subj_id) '_outcome.set']); %#ok<AGROW>
    candidates{end+1} = fullfile(subj_path, [char(subj_id) '_ica.set']); %#ok<AGROW>

    % 再宽松搜索
    dd = dir(fullfile(subj_path, '*.set'));
    for k = 1:numel(dd)
        candidates{end+1} = fullfile(subj_path, dd(k).name); %#ok<AGROW>
    end

    % 去重并取第一个存在的
    candidates = unique(candidates, 'stable');
    for i = 1:numel(candidates)
        if exist(candidates{i}, 'file')
            set_file = candidates{i};
            return;
        end
    end
end

function ch_idx = find_channel_index_in_set(EEG, target_label)
    ch_idx = NaN;

    if ~isfield(EEG, 'chanlocs') || isempty(EEG.chanlocs)
        return;
    end

    labels = strings(1, numel(EEG.chanlocs));
    for k = 1:numel(EEG.chanlocs)
        if isfield(EEG.chanlocs(k), 'labels') && ~isempty(EEG.chanlocs(k).labels)
            labels(k) = string(strtrim(EEG.chanlocs(k).labels));
        else
            labels(k) = "";
        end
    end

    idx = find(strcmpi(labels, target_label), 1);
    if isempty(idx)
        idx = find(strcmpi(strip(labels), target_label), 1);
    end

    if ~isempty(idx)
        ch_idx = idx;
    end
end

function fig = plot_grand_erp_multichannel(data4d, times, channel_names, line_labels, line_colors, toi, title_str)
    % data4d: N x 3 x Chan x Time
    n_subj = size(data4d, 1);
    n_cond = size(data4d, 2);
    n_chan = size(data4d, 3);

    fig = figure('Color','w', 'Position', [80 60 1500 900]);

    for c = 1:n_chan
        subplot(3,3,c); hold on;

        for cond = 1:n_cond
            Y = squeeze(data4d(:, cond, c, :));   % N x Time
            if isempty(Y)
                continue;
            end
            if isvector(Y)
                Y = reshape(Y, 1, []);
            end

            mu = mean(Y, 1, 'omitnan');
            se = std(Y, 0, 1, 'omitnan') ./ sqrt(sum(~all(isnan(Y),2)));

            col = line_colors{cond};

            xx = times(:)';
            yy1 = mu - se;
            yy2 = mu + se;

            fill([xx fliplr(xx)], [yy1 fliplr(yy2)], col, ...
                'FaceAlpha', 0.18, 'EdgeColor', 'none');

            plot(xx, mu, 'Color', col, 'LineWidth', 1.8);
        end

        xline(0, '--k');
        yline(0, '-k');
        xlim(toi);
        grid on;
        box on;
        title(channel_names{c}, 'Interpreter', 'none');
        xlabel('Time (ms)');
        ylabel('Amplitude (\muV)');

        if c == 1
            legend(line_labels, 'Location', 'best', 'Box', 'off');
        end
    end

    if exist('sgtitle', 'file') == 2
        sgtitle(title_str, 'Interpreter', 'none', 'FontWeight', 'bold');
    else
        annotation(fig, 'textbox', [0 0.96 1 0.04], 'String', title_str, ...
            'EdgeColor', 'none', 'HorizontalAlignment', 'center', ...
            'FontWeight', 'bold', 'Interpreter', 'none');
    end
end