%% Outcome_High123_FJ_from_prep_STRICT.m
% 严格贴近原流程版：
% 从 sXX_prep.set 开始，沿用 ICA weights，重新 ICLabel / pop_icflag / pop_subcomp；
% 重新把 outcome 屏的高金额 1元/2元/3元按照下一屏正确(F)/错误(J)拆成 6 个 bin；
% 用 ERPLAB 的 pop_creabasiceventlist + pop_binlister + pop_epochbin 重新 epoch；
% 用和原流程一致的 trial-level 跨屏基线：对应 money/prediction marker 前 -500~0 ms；
% 用和原流程一致的 artifact_reject 参数；
% 用 pop_averager(... Criterion good ...) 生成每个被试 ERP；
% 最后画两套 Grand Average 图：
%   official: -500~1000 ms，不做显示二次基线
%   display : -200~1000 ms，仅用于显示时 re-baseline 到 -200~0 ms

clc; clear; close all;

%% =========================
% 0) 路径与参数
% ==========================
eeglabPath = 'F:\脑电eeglab分析工具\eeglab2025.1.0';
rootDir    = 'G:\output';

% 优先使用原来保留下来的 outcome ERP list 对应被试；如果没有，就扫描 sXX_prep.set
subjectListFile = fullfile(rootDir, 'outcome_erp_list_50.txt');

resultRoot = fullfile(rootDir, 'Outcome_high123_FJ_from_prep_STRICT_results');
if exist(resultRoot, 'dir')
    rmdir(resultRoot, 's');
end
mkdir(resultRoot);

channelsWanted = {'Fz','FCz','Cz','CPz','Pz','POz','Oz'};

epochMs = [-500 1000];          % 与原流程一致
baselineMs = [-500 0];          % 对应 money/prediction marker 前 -500~0 ms
displayReBLMs = [-200 0];       % 仅展示图使用

% 原流程 ICLabel 阈值
iclabelThreshold = [0 0; 0.9 1; 0.8 1; 0 0; 0 0; 0.9 1; 0 0];

% 新 outcome high 1/2/3 F/J marker
newCodes = [271 272 273 274 275 276];
condLabels = {'1Correct','2Correct','3Correct','1Error','2Error','3Error'};
binLabelsCN = {'1元正确','2元正确','3元正确','1元错误','2元错误','3元错误'};

% 是否保存每个被试的新 clean set 和 ERP
saveSubjectCleanSet = true;
saveSubjectERP = true;

%% =========================
% 1) 启动 EEGLAB / ERPLAB
% ==========================
if exist(eeglabPath, 'dir')
    addpath(genpath(eeglabPath));
else
    warning('EEGLAB path does not exist: %s', eeglabPath);
end

if exist('eeglab', 'file') ~= 2
    error('未找到 EEGLAB。请检查 eeglabPath。');
end

try
    [ALLEEG, EEG, CURRENTSET, ALLCOM] = eeglab('nogui'); %#ok<ASGLU>
catch
    [ALLEEG, EEG, CURRENTSET, ALLCOM] = eeglab; %#ok<ASGLU>
    close all;
end

if exist('iclabel', 'file') ~= 2
    error('未找到 ICLabel。请确认 EEGLAB 插件路径正确。');
end
if exist('pop_creabasiceventlist', 'file') ~= 2 || exist('pop_binlister', 'file') ~= 2 || exist('pop_epochbin', 'file') ~= 2
    error('未找到 ERPLAB 的 eventlist/binlister/epochbin 函数。请确认 ERPLAB 已加入路径。');
end

%% =========================
% 2) 被试列表与 binlist
% ==========================
subjectIDs = get_subject_ids(rootDir, subjectListFile);
nSub = numel(subjectIDs);
if nSub == 0
    error('没有找到任何被试。请检查 rootDir 或 subjectListFile。');
end
fprintf('Found %d subjects.\n', nSub);

binListFile = fullfile(resultRoot, 'bin_list_outcome_high123_FJ.txt');
write_custom_binlist(binListFile);

%% =========================
% 3) 主循环
% ==========================
nCond = 6;
nChan = numel(channelsWanted);

times = [];
subjBindata = [];   % subject x condition x channel x time
trialRows = struct([]);
skipRows = struct([]);

for s = 1:nSub
    sid = subjectIDs(s);
    subjDir = fullfile(rootDir, sprintf('s%d', sid));
    prepName = sprintf('s%d_prep.set', sid);
    prepFile = fullfile(subjDir, prepName);

    fprintf('\n[%d/%d] Subject s%d\n', s, nSub, sid);

    if ~exist(prepFile, 'file')
        warning('Missing prep file: %s', prepFile);
        skipRows = append_skip_row(skipRows, sid, prepFile, 'Missing prep file');
        continue;
    end

    try
        %% 3.1 读取 prep.set
        EEG = pop_loadset('filename', prepName, 'filepath', subjDir);
        if EEG.trials ~= 1
            error('prep.set 不是连续数据，EEG.trials = %d', EEG.trials);
        end
        if ~isfield(EEG, 'icaweights') || isempty(EEG.icaweights)
            error('prep.set 中没有 ICA weights，无法沿用原 ICA 结果。');
        end

        %% 3.2 沿用 ICA weights，重新 ICLabel / 成分剔除，和原流程一致
        EEG = iclabel(EEG);
        EEG = pop_icflag(EEG, iclabelThreshold);
        artComps = find(EEG.reject.gcompreject)';
        fprintf('  ICLabel rejected components: %s\n', mat2str(artComps));
        if ~isempty(artComps)
            EEG = pop_subcomp(EEG, artComps, 0, 0);
        end
        EEG = eeg_checkset(EEG);

        % 原流程在 ICA 后调用 add_mark。对 outcome 不是核心，但这里保留以贴近原流程。
        if exist('add_mark', 'file') == 2
            EEG = add_mark(EEG);
        end

        %% 3.3 重新把 outcome 事件编码成 271-276，并同步提取 trial-level baseline
        [EEG, baselineData, rawCounts] = recode_outcome_high123_FJ_and_get_baseline(EEG, baselineMs);

        if sum(rawCounts) == 0
            error('没有识别到任何 1/2/3 元 outcome 正确/错误 trial。');
        end

        %% 3.4 按原流程：eventlist + binlister + epochbin，baseline 暂不自动做
        eventListFile = fullfile(resultRoot, sprintf('s%d_outcome_high123_FJ_eventlist.txt', sid));

        EEG_event = pop_creabasiceventlist(EEG, ...
            'AlphanumericCleaning', 'on', ...
            'BoundaryNumeric', {-99}, ...
            'BoundaryString', {'boundary'}, ...
            'Eventlist', eventListFile);

        EEG_event = pop_binlister(EEG_event, ...
            'BDF', binListFile, ...
            'IndexEL', 1, ...
            'Voutput', 'EEG');

        EEG_event = pop_epochbin(EEG_event, epochMs, 'none');
        EEG_event = eeg_checkset(EEG_event);

        if isempty(times)
            times = EEG_event.times;
            subjBindata = nan(nSub, nCond, nChan, numel(times));
        end

        if EEG_event.trials ~= size(baselineData, 1)
            error(['epoch 数量和 baseline 数量不一致。EEG_event.trials=%d, baseline rows=%d。\n' ...
                   '这通常说明部分事件被 epochbin 排除，需进一步按 EVENTLIST 精确匹配。'], ...
                   EEG_event.trials, size(baselineData,1));
        end

        %% 3.5 严格贴原流程：用 erp_baseline_correction 逻辑做 trial-level baseline
        EEG_event = local_erp_baseline_correction(EEG_event, baselineData);

        %% 3.6 严格贴原流程：artifact_reject 参数
        totalEpochs = EEG_event.trials;
        EEG_event = local_artifact_reject_like_original(EEG_event);

        % 输出 AR 汇总，和原流程类似
        try
            pop_summary_AR_eeg_detection(EEG_event, fullfile(resultRoot, sprintf('s%d_outcome_high123_FJ_as.txt', sid)));
        catch
            warning('pop_summary_AR_eeg_detection failed for s%d.', sid);
        end

        cleanSetName = sprintf('s%d_outcome_high123_FJ_clean.set', sid);
        EEG_event.setname = sprintf('s%d_outcome_high123_FJ_clean', sid);
        if saveSubjectCleanSet
            pop_saveset(EEG_event, 'filename', cleanSetName, 'filepath', resultRoot);
        end

        %% 3.7 严格贴原流程：pop_averager Criterion good
        ERP = pop_averager(EEG_event, ...
            'Criterion', 'good', ...
            'DQ_custom_wins', 0, ...
            'DQ_flag', 1, ...
            'DQ_preavg_txt', 0, ...
            'ExcludeBoundary', 'on', ...
            'SEM', 'on');

        ERP.erpname = sprintf('ERP_s%d_outcome_high123_FJ', sid);

        if saveSubjectERP
            pop_savemyerp(ERP, ...
                'filename', sprintf('s%d_outcome_high123_FJ.erp', sid), ...
                'filepath', resultRoot);
        end

        %% 3.8 取 7 个电极，6 个 bin 的被试平均波，用于最后自定义 SE 阴影图
        chanIdx = nan(1, nChan);
        for c = 1:nChan
            idx = find(strcmpi({ERP.chanlocs.labels}, channelsWanted{c}), 1);
            if isempty(idx)
                error('ERP 中缺少通道：%s', channelsWanted{c});
            end
            chanIdx(c) = idx;
        end

        if size(ERP.bindata,3) < nCond
            error('ERP bin 数小于 6，实际为 %d。', size(ERP.bindata,3));
        end

        subjBindata(s,:,:,:) = permute(double(ERP.bindata(chanIdx,:,1:nCond)), [3 1 2]);

        %% 3.9 trial counts
        acceptedCounts = nan(1,nCond);
        rejectedCounts = nan(1,nCond);
        if isfield(ERP, 'ntrials') && isfield(ERP.ntrials, 'accepted')
            acceptedCounts = ERP.ntrials.accepted(1:min(nCond,numel(ERP.ntrials.accepted)));
        end
        if isfield(ERP, 'ntrials') && isfield(ERP.ntrials, 'rejected')
            rejectedCounts = ERP.ntrials.rejected(1:min(nCond,numel(ERP.ntrials.rejected)));
        end

        trialRows = append_trial_row(trialRows, sid, rawCounts, acceptedCounts, rejectedCounts, artComps, totalEpochs);

        fprintf('  Raw identified trials: %s\n', mat2str(rawCounts));
        fprintf('  ERP accepted trials:   %s\n', mat2str(acceptedCounts));
        fprintf('  ERP rejected trials:   %s\n', mat2str(rejectedCounts));

    catch ME
        warning('Subject s%d failed: %s', sid, ME.message);
        skipRows = append_skip_row(skipRows, sid, prepFile, ME.message);
        continue;
    end
end

%% =========================
% 4) 输出检查表和数据
% ==========================
if ~isempty(trialRows)
    writetable(struct2table(trialRows), fullfile(resultRoot, 'outcome_high123_trial_count_summary.xlsx'), ...
        'Sheet', 'trial_counts');
end
if ~isempty(skipRows)
    writetable(struct2table(skipRows), fullfile(resultRoot, 'skipped_subjects.xlsx'), ...
        'Sheet', 'skipped');
end

save(fullfile(resultRoot, 'outcome_high123_subject_bindata_STRICT.mat'), ...
    'subjBindata', 'times', 'subjectIDs', 'condLabels', 'channelsWanted', '-v7.3');

nValidSub = sum(squeeze(any(any(any(~isnan(subjBindata),4),3),2)));
fprintf('\nValid subjects contributing to plots: %d / %d\n', nValidSub, nSub);

if nValidSub == 0
    error('没有任何有效被试进入绘图。请查看 skipped_subjects.xlsx 和 trial_count_summary。');
end

%% =========================
% 5) 画图：official + display
% ==========================
correctIdx = [1 2 3];
errorIdx   = [4 5 6];

officialCorrectFig = fullfile(resultRoot, 'official_correct_1_2_3_-500_1000_noDisplayReBL.png');
officialErrorFig   = fullfile(resultRoot, 'official_error_1_2_3_-500_1000_noDisplayReBL.png');
displayCorrectFig  = fullfile(resultRoot, 'display_correct_1_2_3_-200_1000_reBL_-200_0.png');
displayErrorFig    = fullfile(resultRoot, 'display_error_1_2_3_-200_1000_reBL_-200_0.png');

plot_grand_conditions(subjBindata, times, channelsWanted, correctIdx, ...
    {'1 yuan correct','2 yuan correct','3 yuan correct'}, ...
    officialCorrectFig, [-500 1000], 'official', displayReBLMs, ...
    'Outcome locked | Correct/F | 1 vs 2 vs 3 yuan | official: baseline from prediction -500~0');

plot_grand_conditions(subjBindata, times, channelsWanted, errorIdx, ...
    {'1 yuan error','2 yuan error','3 yuan error'}, ...
    officialErrorFig, [-500 1000], 'official', displayReBLMs, ...
    'Outcome locked | Error/J | 1 vs 2 vs 3 yuan | official: baseline from prediction -500~0');

plot_grand_conditions(subjBindata, times, channelsWanted, correctIdx, ...
    {'1 yuan correct','2 yuan correct','3 yuan correct'}, ...
    displayCorrectFig, [-200 1000], 'display_reBL', displayReBLMs, ...
    'Outcome locked | Correct/F | 1 vs 2 vs 3 yuan | display: reBL -200~0');

plot_grand_conditions(subjBindata, times, channelsWanted, errorIdx, ...
    {'1 yuan error','2 yuan error','3 yuan error'}, ...
    displayErrorFig, [-200 1000], 'display_reBL', displayReBLMs, ...
    'Outcome locked | Error/J | 1 vs 2 vs 3 yuan | display: reBL -200~0');

fprintf('\n=== DONE ===\n');
fprintf('Result folder: %s\n', resultRoot);

%% ========================================================================
% Local functions
% ========================================================================

function write_custom_binlist(binListFile)
fid = fopen(binListFile, 'w');
if fid == -1
    error('Cannot create binlist file: %s', binListFile);
end
fprintf(fid, 'bin1\n1元正确\n.{271}\n\n');
fprintf(fid, 'bin2\n2元正确\n.{272}\n\n');
fprintf(fid, 'bin3\n3元正确\n.{273}\n\n');
fprintf(fid, 'bin4\n1元错误\n.{274}\n\n');
fprintf(fid, 'bin5\n2元错误\n.{275}\n\n');
fprintf(fid, 'bin6\n3元错误\n.{276}\n');
fclose(fid);
end

function subjectIDs = get_subject_ids(rootDir, subjectListFile)
subjectIDs = [];
if exist(subjectListFile, 'file')
    lines = readlines(subjectListFile);
    lines = strtrim(lines(lines ~= ""));
    for i = 1:numel(lines)
        sid = extract_sid(char(lines(i)));
        if ~isnan(sid)
            subjectIDs(end+1,1) = sid; %#ok<AGROW>
        end
    end
else
    d = dir(fullfile(rootDir, 's*', 's*_prep.set'));
    for i = 1:numel(d)
        sid = extract_sid(fullfile(d(i).folder, d(i).name));
        if ~isnan(sid)
            subjectIDs(end+1,1) = sid; %#ok<AGROW>
        end
    end
end
subjectIDs = unique(sort(subjectIDs));
end

function sid = extract_sid(p)
tok = regexp(p, 's(\d+)_', 'tokens', 'once');
if isempty(tok)
    tok = regexp(p, '[\\/]+s(\d+)[\\/]+', 'tokens', 'once');
end
if isempty(tok)
    sid = nan;
else
    sid = str2double(tok{1});
end
end

function [EEG, baselineData, rawCounts] = recode_outcome_high123_FJ_and_get_baseline(EEG, baselineMs)
% 与 edit_event.m 的 outcome 逻辑一致，但把 [71:73] 拆为 71/72/73，
% 并合并正面/反面 outcome。
% 同步提取每个新 outcome trial 对应 money/prediction marker 前 -500~0 ms 的 baseline。

% 确保 event type 是 numeric
n_events = length(EEG.event);
eventNum = nan(1, n_events);
for i = 1:n_events
    val = event_type_to_num(EEG.event(i).type);
    if isnan(val)
        error('Event type at index %d cannot be converted to numeric/string numeric.', i);
    end
    EEG.event(i).type = val;
    eventNum(i) = val;
end

moneyCodes   = [71 72 73];              % 1/2/3 元
outcomeCodes = [19 66 77 29 67 78];     % 正面/反面 outcome 合并
correctCodes = [11 16 38];              % 正确/F
errorCodes   = [12 26 48];              % 错误/J
newCodes     = [271 272 273 274 275 276];

max_gap = 5;
rawCounts = zeros(1,6);
baselineData = [];
baselineRows = {};

srate = EEG.srate;
baseOffsets = round(baselineMs(1)/1000*srate) : round(baselineMs(2)/1000*srate);

for i = 1:n_events
    if ~ismember(eventNum(i), outcomeCodes)
        continue;
    end

    % 左侧 5 个 event 内找 money marker，取最近的一个
    leftIdx = max(1, i-max_gap):(i-1);
    moneyPos = leftIdx(ismember(eventNum(leftIdx), moneyCodes));
    if isempty(moneyPos)
        continue;
    end
    moneyEventIdx = moneyPos(end);
    moneyCode = eventNum(moneyEventIdx);
    amountIdx = find(moneyCodes == moneyCode, 1);

    % 右侧 5 个 event 内找正确/错误 marker，取最早出现的分类
    rightIdx = (i+1):min(n_events, i+max_gap);
    cPos = rightIdx(ismember(eventNum(rightIdx), correctCodes));
    ePos = rightIdx(ismember(eventNum(rightIdx), errorCodes));

    if isempty(cPos) && isempty(ePos)
        continue;
    elseif ~isempty(cPos) && (isempty(ePos) || cPos(1) < ePos(1))
        condIdx = amountIdx;       % 1/2/3 correct
    else
        condIdx = 3 + amountIdx;   % 1/2/3 error
    end

    % baseline：对应 money/prediction marker 前 -500~0 ms
    moneyLat = round(EEG.event(moneyEventIdx).latency);
    baseIdx = moneyLat + baseOffsets;
    if min(baseIdx) < 1 || max(baseIdx) > EEG.pnts
        continue;
    end

    baseVal = mean(double(EEG.data(:, baseIdx)), 2, 'omitnan')'; % 1 x channels

    EEG.event(i).type = newCodes(condIdx);
    eventNum(i) = newCodes(condIdx);

    rawCounts(condIdx) = rawCounts(condIdx) + 1;
    baselineRows{end+1,1} = baseVal; %#ok<AGROW>
end

if ~isempty(baselineRows)
    baselineData = cell2mat(baselineRows);
else
    baselineData = zeros(0, EEG.nbchan);
end

EEG = eeg_checkset(EEG, 'eventconsistency');
end

function val = event_type_to_num(x)
if isnumeric(x)
    val = double(x);
    return;
end
s = char(string(x));
tok = regexp(s, '\(([-+]?\d+)\)', 'tokens', 'once');
if ~isempty(tok)
    val = str2double(tok{1});
    return;
end
tok = regexp(s, '[-+]?\d+', 'match');
if isempty(tok)
    val = nan;
else
    val = str2double(tok{1});
end
end

function EEG = local_erp_baseline_correction(EEG, baselineData)
% 与 erp_baseline_correction.m 等价：
% baselineData: trials x channels
raw_erp = EEG.data;
bcl_erp = raw_erp;
n_trials = size(raw_erp, 3);
n_timepoints = size(raw_erp, 2);

if size(baselineData,1) ~= n_trials
    error('baselineData rows (%d) != EEG trials (%d)', size(baselineData,1), n_trials);
end
if size(baselineData,2) ~= size(raw_erp,1)
    error('baselineData channels (%d) != EEG channels (%d)', size(baselineData,2), size(raw_erp,1));
end

for t = 1:n_trials
    baseline_matrix = repmat(baselineData(t,:)', 1, n_timepoints);
    bcl_erp(:,:,t) = raw_erp(:,:,t) - baseline_matrix;
end
EEG.data = bcl_erp;
end

function EEG = local_artifact_reject_like_original(EEG)
% 与 artifact_reject.m 参数一致
EEG = pop_artmwppth(EEG, ...
    'Channel', 1:60, ...
    'Flag', [1 2], ...
    'Threshold', 100, ...
    'Twindow', [0 1000], ...
    'Windowsize', 200, ...
    'Windowstep', 100);

EEG = pop_artdiff(EEG, ...
    'Channel', 1:60, ...
    'Flag', [1 3], ...
    'Threshold', 30, ...
    'Twindow', [0 1000]);

EEG = pop_artextval(EEG, ...
    'Channel', 1:60, ...
    'Flag', [1 4], ...
    'Threshold', [-200 200], ...
    'Twindow', [0 1000]);

EEG = eeg_checkset(EEG);

try
    EEG = pop_syncroartifacts(EEG, 'Direction', 'bidirectional');
catch
    warning('pop_syncroartifacts failed; continuing.');
end
end

function rows = append_trial_row(rows, sid, rawCounts, acceptedCounts, rejectedCounts, artComps, totalEpochs)
rows(end+1).SubjectID = sid; %#ok<AGROW>
rows(end).TotalEpochs = totalEpochs;
labels = {'1C','2C','3C','1E','2E','3E'};
for k = 1:numel(labels)
    rows(end).(['Raw_' labels{k}]) = rawCounts(k);
    rows(end).(['Accepted_' labels{k}]) = get_or_nan(acceptedCounts, k);
    rows(end).(['Rejected_' labels{k}]) = get_or_nan(rejectedCounts, k);
end
rows(end).RejectedICs = string(mat2str(artComps));
end

function x = get_or_nan(v,k)
if numel(v) >= k
    x = v(k);
else
    x = nan;
end
end

function rows = append_skip_row(rows, sid, prepFile, reason)
rows(end+1).SubjectID = sid; %#ok<AGROW>
rows(end).PrepFile = string(prepFile);
rows(end).Reason = string(reason);
end

function plot_grand_conditions(subjBindata, times, channelsWanted, condIdx, condPlotLabels, figPath, xlimRange, mode, displayReBLMs, titleStr)
% subjBindata: subject x condition x channel x time
data = subjBindata(:,condIdx,:,:);

if strcmp(mode, 'display_reBL')
    baseMask = times >= displayReBLMs(1) & times <= displayReBLMs(2);
    for s = 1:size(data,1)
        for c = 1:size(data,2)
            for ch = 1:size(data,3)
                y = squeeze(data(s,c,ch,:))';
                if all(isnan(y)), continue; end
                baseVal = mean(y(baseMask), 'omitnan');
                data(s,c,ch,:) = y - baseVal;
            end
        end
    end
end

nChan = numel(channelsWanted);
nCond = numel(condIdx);
colors = [0 0 0; 1 0 0; 0 0 1];

fig = figure('Visible','off', 'Color','w', 'Position',[80 80 1250 800]);
tiledlayout(3,3, 'Padding','compact', 'TileSpacing','compact');

for ch = 1:nChan
    nexttile;
    hold on;

    allY = [];
    for c = 1:nCond
        thisData = squeeze(data(:,c,ch,:)); % subject x time
        m = mean(thisData, 1, 'omitnan');
        se = std(thisData, 0, 1, 'omitnan') ./ sqrt(sum(~isnan(thisData),1));
        allY = [allY, m-se, m+se]; %#ok<AGROW>
    end

    ymin = min(allY, [], 'omitnan');
    ymax = max(allY, [], 'omitnan');
    if isempty(ymin) || isempty(ymax) || isnan(ymin) || isnan(ymax)
        ymin = -5; ymax = 5;
    end
    pad = 0.10 * max(abs([ymin ymax]));
    if pad == 0 || isnan(pad), pad = 1; end
    ymin = ymin - pad; ymax = ymax + pad;

    if strcmp(mode, 'display_reBL')
        patch([displayReBLMs(1) displayReBLMs(2) displayReBLMs(2) displayReBLMs(1)], ...
              [ymin ymin ymax ymax], [0.90 0.94 1.00], ...
              'EdgeColor','none', 'FaceAlpha',0.40, 'HandleVisibility','off');
    else
        patch([-500 0 0 -500], [ymin ymin ymax ymax], [0.94 0.94 0.94], ...
              'EdgeColor','none', 'FaceAlpha',0.30, 'HandleVisibility','off');
    end

    h = gobjects(1,nCond);
    for c = 1:nCond
        thisData = squeeze(data(:,c,ch,:));
        m = mean(thisData, 1, 'omitnan');
        se = std(thisData, 0, 1, 'omitnan') ./ sqrt(sum(~isnan(thisData),1));
        h(c) = plot_with_se(times, m, se, colors(c,:), condPlotLabels{c});
    end

    xline(0, 'k--', 'LineWidth', 1);
    yline(0, 'k:', 'LineWidth', 1);
    xlim(xlimRange);
    ylim([ymin ymax]);
    title(channelsWanted{ch}, 'Interpreter','none');
    xlabel('Time (ms)');
    ylabel('Amplitude (\muV)');
    grid on; box on;

    if ch == 1
        legend(h, condPlotLabels, 'Location','best', 'Interpreter','none');
    end
end

sgtitle(titleStr, 'Interpreter','none', 'FontSize', 14);

try
    exportgraphics(fig, figPath, 'Resolution', 300);
catch
    saveas(fig, figPath);
end
close(fig);
end

function hLine = plot_with_se(times, m, se, colorVal, labelTxt)
x = times(:)';
m = m(:)';
se = se(:)';
fill([x fliplr(x)], [m-se fliplr(m+se)], colorVal, ...
    'FaceAlpha', 0.16, 'EdgeColor','none', 'HandleVisibility','off');
hLine = plot(x, m, 'Color', colorVal, 'LineWidth', 2, 'DisplayName', labelTxt);
end
