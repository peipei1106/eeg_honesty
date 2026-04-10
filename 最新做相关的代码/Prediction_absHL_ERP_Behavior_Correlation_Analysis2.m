%% Prediction_absHL_analysis_v2.m
% Prediction阶段：|High-Low|、相关、50/50与30/30分组、行为散点图、分组波形图
% 不覆盖旧结果：自动创建带时间戳的新结果文件夹
% Low = 黑, Mid = 红, High = 蓝

clc; clear; close all;

%% =========================
% 0) 基本配置
% ==========================
eeglabPath   = 'F:\脑电eeglab分析工具\eeglab2025.1.0';
rootDir      = 'I:\output';
behaviorFile = 'I:\output\All participants'' FJ key press data across all monetary conditions.xlsx';

% 新结果目录：不覆盖旧结果
resultRootBase = 'I:\output\Prediction_absHL_analysis_v2';
timeStamp      = datestr(now, 'yyyymmdd_HHMMSS');
resultRoot     = [resultRootBase '_' timeStamp];

% 只分析 prediction_erp_list_50.txt 对应被试
subjectIDs = [ ...
    1 2 4 5 7 8 10 11 12 13 15 18 19 20 22 23 24 25 26 28 ...
    29 30 31 32 33 35 36 37 39 40 41 42 43 44 45 46 48 50 51 52 ...
    55 56 57 59 60 61 62 63 65 67 69 70 74 75 77 80 81 84 87 88 ...
    92 94 95 96 97 98 103 104 105 106 107 108 109 111 113 115 116 118 ...
    120 121 122 123 125 127 128 131 132 133 134 135 136 138 139 140 ...
    141 142 143 145 146 147 148 149 152 153 154 155 ...
];

channelsWanted = {'Fz','FCz','Cz','CPz','Pz','POz','Oz'};
timeWindows    = [320 500; 350 500; 380 500];
timeWinNames   = {'320_500ms','350_500ms','380_500ms'};
metricNames    = {'MeanAmp','PosPeak'}; % 平均波幅、正向peak（时间窗内最大值）
waveXLim       = [-200 1000];
meanSEShift    = 0.18;

targetMoney = [0.01 0.02 0.03 0.1 0.2 0.3 1 2 3];
lowMoney    = [0.01 0.02 0.03];
midMoney    = [0.1  0.2  0.3];
highMoney   = [1 2 3];

% 输出文件夹
dirBinCheck = fullfile(resultRoot, '00_bin_check');
dirTables   = fullfile(resultRoot, '01_tables');
dirBehAll   = fullfile(resultRoot, '02_behavior_all_subjects');
dirBeh50    = fullfile(resultRoot, '03_behavior_group_50_50');
dirBeh30    = fullfile(resultRoot, '04_behavior_group_30_30');
dirCorrAll  = fullfile(resultRoot, '05_correlation_nogroup');
dirCorr50   = fullfile(resultRoot, '06_correlation_group_50_50');
dirCorr30   = fullfile(resultRoot, '07_correlation_group_30_30');
dirWave50   = fullfile(resultRoot, '08_waveform_group_50_50');
dirWave30   = fullfile(resultRoot, '09_waveform_group_30_30');
dirSigCorr  = fullfile(resultRoot, '10_sig_correlation_any');

mkdir_if_needed(resultRoot);
mkdir_if_needed(dirBinCheck);
mkdir_if_needed(dirTables);
mkdir_if_needed(dirBehAll);
mkdir_if_needed(dirBeh50);
mkdir_if_needed(dirBeh30);
mkdir_if_needed(dirCorrAll);
mkdir_if_needed(dirCorr50);
mkdir_if_needed(dirCorr30);
mkdir_if_needed(dirWave50);
mkdir_if_needed(dirWave30);
mkdir_if_needed(dirSigCorr);

fprintf('=== Prediction abs(H-L) analysis started ===\n');
fprintf('New result folder: %s\n', resultRoot);

%% =========================
% 1) 启动 EEGLAB / ERPLAB
% ==========================
if exist(eeglabPath, 'dir')
    addpath(genpath(eeglabPath));
end

if exist('eeglab', 'file') ~= 2
    error('未找到 EEGLAB。请确认 eeglabPath 是否正确：%s', eeglabPath);
end

try
    [ALLEEG, EEG, CURRENTSET, ALLCOM] = eeglab('nogui'); %#ok<ASGLU>
catch
    [ALLEEG, EEG, CURRENTSET, ALLCOM] = eeglab; %#ok<ASGLU>
    close all;
end

if exist('pop_loaderp', 'file') ~= 2
    error('未找到 ERPLAB 的 pop_loaderp。请确认 ERPLAB 已正确加入路径。');
end

%% =========================
% 2) 读取并清理行为表
% ==========================
if ~exist(behaviorFile, 'file')
    error('行为文件不存在：%s', behaviorFile);
end

behTable = readtable(behaviorFile, 'Sheet', 1, 'VariableNamingRule', 'preserve');

if width(behTable) < 4
    error('行为表至少需要4列：Subject / money / judgment.RESP / judgment.RESP times');
end

behSubject = to_numeric_vector(behTable{:,1});
behMoney   = round(to_numeric_vector(behTable{:,2}), 3);
behResp    = upper(strtrim(string(behTable{:,3})));
behResp    = regexprep(behResp, '\s+', '');
behTimes   = to_numeric_vector(behTable{:,4});

validRow = ~isnan(behSubject) & ~isnan(behMoney) & ~isnan(behTimes) & (behResp=="F" | behResp=="J");
behSubject = behSubject(validRow);
behMoney   = behMoney(validRow);
behResp    = behResp(validRow);
behTimes   = behTimes(validRow);

% 只保留9个目标金额
isTargetMoney = ismember(behMoney, round(targetMoney, 3));
behSubject = behSubject(isTargetMoney);
behMoney   = behMoney(isTargetMoney);
behResp    = behResp(isTargetMoney);
behTimes   = behTimes(isTargetMoney);

%% =========================
% 3) 行为汇总（每被试）
% ==========================
nSub  = numel(subjectIDs);
nChan = numel(channelsWanted);
nTw   = size(timeWindows, 1);

behSummary = table();
behSummary.SubjectID        = subjectIDs(:);
behSummary.RawTargetRows    = zeros(nSub,1);
behSummary.LowF             = nan(nSub,1);
behSummary.MidF             = nan(nSub,1);
behSummary.HighF            = nan(nSub,1);
behSummary.LowJ             = nan(nSub,1);
behSummary.MidJ             = nan(nSub,1);
behSummary.HighJ            = nan(nSub,1);
behSummary.TotalF           = nan(nSub,1);
behSummary.TotalJ           = nan(nSub,1);
behSummary.TotalAll         = nan(nSub,1);
behSummary.TotalFRatio      = nan(nSub,1);
behSummary.BehaviorValid    = false(nSub,1);
behSummary.BehaviorNote     = strings(nSub,1);

for i = 1:nSub
    sid = subjectIDs(i);
    smask = (behSubject == sid);

    behSummary.RawTargetRows(i) = sum(smask);

    if ~any(smask)
        behSummary.BehaviorNote(i) = "No behavior rows";
        continue;
    end

    [lowF, lowJ, noteLow]    = sum_FJ_for_money_group(behSubject, behMoney, behResp, behTimes, sid, lowMoney);
    [midF, midJ, noteMid]    = sum_FJ_for_money_group(behSubject, behMoney, behResp, behTimes, sid, midMoney);
    [highF, highJ, noteHigh] = sum_FJ_for_money_group(behSubject, behMoney, behResp, behTimes, sid, highMoney);

    behSummary.LowF(i)  = lowF;
    behSummary.MidF(i)  = midF;
    behSummary.HighF(i) = highF;
    behSummary.LowJ(i)  = lowJ;
    behSummary.MidJ(i)  = midJ;
    behSummary.HighJ(i) = highJ;

    totalF   = lowF + midF + highF;
    totalJ   = lowJ + midJ + highJ;
    totalAll = totalF + totalJ;

    behSummary.TotalF(i)      = totalF;
    behSummary.TotalJ(i)      = totalJ;
    behSummary.TotalAll(i)    = totalAll;
    behSummary.TotalFRatio(i) = totalF ./ totalAll;

    notes = strings(0,1);
    if strlength(noteLow)  > 0, notes(end+1) = noteLow;  end %#ok<SAGROW>
    if strlength(noteMid)  > 0, notes(end+1) = noteMid;  end %#ok<SAGROW>
    if strlength(noteHigh) > 0, notes(end+1) = noteHigh; end %#ok<SAGROW>

    if all(~isnan([lowF lowJ midF midJ highF highJ])) && totalAll > 0
        behSummary.BehaviorValid(i) = true;
    else
        behSummary.BehaviorValid(i) = false;
        if totalAll <= 0
            notes(end+1) = "TotalAll <= 0"; %#ok<SAGROW>
        end
    end

    if isempty(notes)
        behSummary.BehaviorNote(i) = "OK";
    else
        behSummary.BehaviorNote(i) = strjoin(unique(notes), '; ');
    end
end

%% =========================
% 4) 逐被试读取 Prediction ERP
% ==========================
erpSummary = table();
erpSummary.SubjectID          = subjectIDs(:);
erpSummary.ERPFileExists      = false(nSub,1);
erpSummary.ERPLoaded          = false(nSub,1);
erpSummary.ChannelsOK         = false(nSub,1);
erpSummary.BinCheckOK         = false(nSub,1);
erpSummary.ERPValid           = false(nSub,1);
erpSummary.ERPNote            = strings(nSub,1);
erpSummary.ERPFile            = strings(nSub,1);
erpSummary.BindescrRaw        = strings(nSub,1);
erpSummary.BindescrAmounts    = strings(nSub,1);
erpSummary.MatchedTargetBins  = strings(nSub,1);

erpTimes = [];
lowWaves  = [];
midWaves  = [];
highWaves = [];

absDiffMean = nan(nSub, nChan, nTw);
absDiffPeak = nan(nSub, nChan, nTw);

for i = 1:nSub
    sid = subjectIDs(i);
    erpFile = fullfile(rootDir, sprintf('s%d', sid), sprintf('s%d_prediction.erp', sid));
    erpSummary.ERPFile(i) = string(erpFile);

    if ~exist(erpFile, 'file')
        erpSummary.ERPNote(i) = "ERP file missing";
        continue;
    end
    erpSummary.ERPFileExists(i) = true;

    try
        [fp, fn, fe] = fileparts(erpFile);
        ERP = pop_loaderp('filename', [fn fe], 'filepath', fp);
        erpSummary.ERPLoaded(i) = true;

        % 通道检查
        chanIdx = nan(1, nChan);
        missingChannels = strings(0,1);
        for c = 1:nChan
            idx = find(strcmpi({ERP.chanlocs.labels}, channelsWanted{c}), 1);
            if isempty(idx)
                missingChannels(end+1) = string(channelsWanted{c}); %#ok<SAGROW>
            else
                chanIdx(c) = idx;
            end
        end

        if any(isnan(chanIdx))
            erpSummary.ERPNote(i) = "Missing channels: " + strjoin(missingChannels, ', ');
            continue;
        end
        erpSummary.ChannelsOK(i) = true;

        % times 检查
        if isempty(erpTimes)
            erpTimes = double(ERP.times(:))';
            lowWaves  = nan(nSub, nChan, numel(erpTimes));
            midWaves  = nan(nSub, nChan, numel(erpTimes));
            highWaves = nan(nSub, nChan, numel(erpTimes));
        else
            thisTimes = double(ERP.times(:))';
            if numel(thisTimes) ~= numel(erpTimes) || any(abs(thisTimes - erpTimes) > 1e-9)
                erpSummary.ERPNote(i) = "ERP.times mismatch";
                continue;
            end
        end

        % bindescr 自动解析
        bindescr = flatten_to_strings(ERP.bindescr);
        erpSummary.BindescrRaw(i) = strjoin(bindescr, ' | ');

        binAmounts = nan(1, numel(bindescr));
        for b = 1:numel(bindescr)
            binAmounts(b) = extract_first_number(bindescr{b});
        end
        erpSummary.BindescrAmounts(i) = strjoin(compose('%g', binAmounts(~isnan(binAmounts))), ', ');

        targetBins = nan(1, numel(targetMoney));
        for t = 1:numel(targetMoney)
            idx = find(abs(round(binAmounts,3) - round(targetMoney(t),3)) < 1e-9, 1, 'first');
            if ~isempty(idx)
                targetBins(t) = idx;
            end
        end

        if any(isnan(targetBins))
            erpSummary.ERPNote(i) = "Cannot match all 9 target bins from bindescr";
            continue;
        end

        erpSummary.BinCheckOK(i) = true;
        erpSummary.MatchedTargetBins(i) = mat2str(targetBins);

        % 低/中/高金额组波形（每组3个金额 bin 先平均）
        bindata = double(ERP.bindata(chanIdx, :, :)); % chan x time x bin
        lowBins  = targetBins(1:3);
        midBins  = targetBins(4:6);
        highBins = targetBins(7:9);

        lowTmp  = mean(bindata(:,:,lowBins),  3, 'omitnan');
        midTmp  = mean(bindata(:,:,midBins),  3, 'omitnan');
        highTmp = mean(bindata(:,:,highBins), 3, 'omitnan');

        lowWaves(i,:,:)  = lowTmp;
        midWaves(i,:,:)  = midTmp;
        highWaves(i,:,:) = highTmp;

        % 每个通道 × 时间窗下的 |高-低|
        for c = 1:nChan
            for tw = 1:nTw
                tmask = (erpTimes >= timeWindows(tw,1)) & (erpTimes <= timeWindows(tw,2));
                if ~any(tmask)
                    continue;
                end

                lowSeg  = squeeze(lowTmp(c,  tmask));
                highSeg = squeeze(highTmp(c, tmask));

                lowMeanVal  = mean(lowSeg,  'omitnan');
                highMeanVal = mean(highSeg, 'omitnan');

                lowPeakVal  = max(lowSeg);
                highPeakVal = max(highSeg);

                absDiffMean(i,c,tw) = abs(highMeanVal - lowMeanVal);
                absDiffPeak(i,c,tw) = abs(highPeakVal - lowPeakVal);
            end
        end

        erpSummary.ERPValid(i) = true;
        erpSummary.ERPNote(i)  = "OK";

    catch ME
        erpSummary.ERPNote(i) = "Load/parse error: " + string(ME.message);
    end
end

%% =========================
% 5) 主检查表
% ==========================
binCheckSummary = table();
binCheckSummary.SubjectID         = subjectIDs(:);
binCheckSummary.ERPFile           = erpSummary.ERPFile;
binCheckSummary.ERPFileExists     = erpSummary.ERPFileExists;
binCheckSummary.ERPLoaded         = erpSummary.ERPLoaded;
binCheckSummary.ChannelsOK        = erpSummary.ChannelsOK;
binCheckSummary.BinCheckOK        = erpSummary.BinCheckOK;
binCheckSummary.ERPValid          = erpSummary.ERPValid;
binCheckSummary.ERPNote           = erpSummary.ERPNote;
binCheckSummary.BindescrRaw       = erpSummary.BindescrRaw;
binCheckSummary.BindescrAmounts   = erpSummary.BindescrAmounts;
binCheckSummary.MatchedTargetBins = erpSummary.MatchedTargetBins;

binCheckSummary.BehaviorRows      = behSummary.RawTargetRows;
binCheckSummary.LowF              = behSummary.LowF;
binCheckSummary.MidF              = behSummary.MidF;
binCheckSummary.HighF             = behSummary.HighF;
binCheckSummary.LowJ              = behSummary.LowJ;
binCheckSummary.MidJ              = behSummary.MidJ;
binCheckSummary.HighJ             = behSummary.HighJ;
binCheckSummary.TotalF            = behSummary.TotalF;
binCheckSummary.TotalJ            = behSummary.TotalJ;
binCheckSummary.TotalAll          = behSummary.TotalAll;
binCheckSummary.TotalFRatio       = behSummary.TotalFRatio;
binCheckSummary.BehaviorValid     = behSummary.BehaviorValid;
binCheckSummary.BehaviorNote      = behSummary.BehaviorNote;

binCheckSummary.IncludeBaseAnalysis = erpSummary.ERPValid & behSummary.BehaviorValid;
binCheckSummary.ExclusionReason     = strings(nSub,1);

for i = 1:nSub
    reasons = strings(0,1);
    if ~erpSummary.ERPValid(i),      reasons(end+1) = "ERP invalid"; end %#ok<SAGROW>
    if ~behSummary.BehaviorValid(i), reasons(end+1) = "Behavior invalid"; end %#ok<SAGROW>
    if isempty(reasons)
        binCheckSummary.ExclusionReason(i) = "";
    else
        binCheckSummary.ExclusionReason(i) = strjoin(reasons, '; ');
    end
end

binCheckFile = fullfile(dirBinCheck, 'bin_check_summary.xlsx');
writetable(binCheckSummary, binCheckFile, 'Sheet', 'bin_check_summary');

%% =========================
% 6) 不分组行为散点图（全体有效行为被试）
% ==========================
validBehOnly = behSummary.BehaviorValid;
countsAll = [behSummary.LowF(validBehOnly), behSummary.MidF(validBehOnly), behSummary.HighF(validBehOnly)];

if ~isempty(countsAll)
    figPath = fullfile(dirBehAll, 'behavior_scatter_all_valid_subjects.png');
    titleStr = sprintf('Behavior F counts | All valid behavior subjects | n=%d', size(countsAll,1));
    make_behavior_scatter(figPath, countsAll, titleStr, meanSEShift);
end

%% =========================
% 7) 主分析循环
% ==========================
corrSummary = table( ...
    strings(0,1), strings(0,1), strings(0,1), strings(0,1), strings(0,1), ...
    zeros(0,1), nan(0,1), nan(0,1), nan(0,1), nan(0,1), ...
    false(0,1), strings(0,1), ...
    strings(0,1), strings(0,1), strings(0,1), ...
    'VariableNames', {'Channel','TimeWindow','Metric','AnalysisType','GroupLabel', ...
    'N','SpearmanRho','SpearmanP','PearsonR','PearsonP', ...
    'SigAny','SigFigPath', ...
    'CorrFigPath','BehaviorFigPath','WaveFigPath'});

subjectMetricRows = [];

for c = 1:nChan
    chName = channelsWanted{c};

    for tw = 1:nTw
        twName = timeWinNames{tw};

        xMean = squeeze(absDiffMean(:,c,tw));
        xPeak = squeeze(absDiffPeak(:,c,tw));

        for m = 1:2
            metricName = metricNames{m};
            if strcmp(metricName, 'MeanAmp')
                xAll = xMean;
                xLabel = '|High - Low| Mean amplitude (\muV)';
            else
                xAll = xPeak;
                xLabel = '|High - Low| Positive peak amplitude (\muV)';
            end

            yAll = behSummary.TotalFRatio;
            baseValid = binCheckSummary.IncludeBaseAnalysis & ~isnan(xAll) & ~isnan(yAll);

            subjectMetricRows = [subjectMetricRows; make_subject_metric_rows( ...
                subjectIDs(:), chName, twName, metricName, xAll, ...
                behSummary.TotalFRatio, behSummary.LowF, behSummary.MidF, behSummary.HighF, baseValid)]; %#ok<AGROW>

            % ---- 不分组相关图 ----
            if sum(baseValid) >= 3
                x = xAll(baseValid);
                y = yAll(baseValid);

                outDir = fullfile(dirCorrAll, metricName, chName, twName);
                mkdir_if_needed(outDir);

                figPath = fullfile(outDir, sprintf('corr_%s_%s_%s_ALL.png', metricName, chName, twName));
                line1 = sprintf('%s | %s | %s | ALL | n=%d', chName, twName, metricName, numel(x));
                make_corr_plot(figPath, x, y, line1, xLabel, 'Total F ratio');

                [rho, pS, r, pP] = compute_corrs(x, y);

                sigFigPath = archive_sig_corr(figPath, dirSigCorr, 'NoGroup', metricName, chName, twName, 'ALL', pS, pP);
                sigAny = strlength(string(sigFigPath)) > 0;

                corrSummary = [corrSummary; {string(chName), string(twName), string(metricName), ...
                    "NoGroup", "ALL", numel(x), rho, pS, r, pP, ...
                    sigAny, string(sigFigPath), ...
                    string(figPath), "", ""}]; %#ok<AGROW>
            end

            % ---- 50/50 分组 ----
            idxBase = find(baseValid);
            [idxLow50, idxHigh50] = split_exact_halves(xAll, idxBase);

            groupInfo50 = {
                idxLow50,  'Low50',  dirCorr50, dirBeh50, dirWave50;
                idxHigh50, 'High50', dirCorr50, dirBeh50, dirWave50;
            };

            for gi = 1:size(groupInfo50,1)
                idxGroup = groupInfo50{gi,1};
                gLabel   = groupInfo50{gi,2};
                gCorrDir = groupInfo50{gi,3};
                gBehDir  = groupInfo50{gi,4};
                gWaveDir = groupInfo50{gi,5};

                if isempty(idxGroup)
                    continue;
                end

                corrFigPath = "";
                rho = nan; pS = nan; r = nan; pP = nan;
                if numel(idxGroup) >= 3
                    x = xAll(idxGroup);
                    y = yAll(idxGroup);

                    outDir = fullfile(gCorrDir, metricName, chName, twName, gLabel);
                    mkdir_if_needed(outDir);

                    corrFigPath = fullfile(outDir, sprintf('corr_%s_%s_%s_%s.png', metricName, chName, twName, gLabel));
                    line1 = sprintf('%s | %s | %s | 50/50 | %s | n=%d', chName, twName, metricName, gLabel, numel(x));
                    make_corr_plot(corrFigPath, x, y, line1, xLabel, 'Total F ratio');

                    [rho, pS, r, pP] = compute_corrs(x, y);
                end

                behFigPath = "";
                counts = [behSummary.LowF(idxGroup), behSummary.MidF(idxGroup), behSummary.HighF(idxGroup)];
                if ~isempty(counts)
                    outDir = fullfile(gBehDir, metricName, chName, twName, gLabel);
                    mkdir_if_needed(outDir);

                    behFigPath = fullfile(outDir, sprintf('behavior_Fcount_%s_%s_%s_%s.png', metricName, chName, twName, gLabel));
                    titleStr = sprintf('Behavior F counts | 50/50 | %s | %s | %s | n=%d', metricName, chName, gLabel, size(counts,1));
                    make_behavior_scatter(behFigPath, counts, titleStr, meanSEShift);
                end

                waveFigPath = "";
                if ~isempty(idxGroup) && ~isempty(erpTimes)
                    outDir = fullfile(gWaveDir, metricName, chName, twName, gLabel);
                    mkdir_if_needed(outDir);

                    waveFigPath = fullfile(outDir, sprintf('wave_%s_%s_%s_%s.png', metricName, chName, twName, gLabel));

                    lowData  = squeeze(lowWaves(idxGroup,  c, :));
                    midData  = squeeze(midWaves(idxGroup,  c, :));
                    highData = squeeze(highWaves(idxGroup, c, :));

                    waveTitle = sprintf('Prediction ERP | 50/50 | %s | %s | %s | n=%d', metricName, chName, gLabel, size(lowData,1));
                    make_wave_plot(waveFigPath, erpTimes, lowData, midData, highData, waveTitle, waveXLim, timeWindows(tw,:));
                end

                sigFigPath = archive_sig_corr(corrFigPath, dirSigCorr, 'Split50', metricName, chName, twName, gLabel, pS, pP);
                sigAny = strlength(string(sigFigPath)) > 0;

                corrSummary = [corrSummary; {string(chName), string(twName), string(metricName), ...
                    "Split50", string(gLabel), numel(idxGroup), rho, pS, r, pP, ...
                    sigAny, string(sigFigPath), ...
                    string(corrFigPath), string(behFigPath), string(waveFigPath)}]; %#ok<AGROW>
            end

            % ---- 30/30 分组 ----
            [idxLow30, idxHigh30] = split_top_bottom_30(xAll, idxBase);

            groupInfo30 = {
                idxLow30,  'Low30',  dirCorr30, dirBeh30, dirWave30;
                idxHigh30, 'High30', dirCorr30, dirBeh30, dirWave30;
            };

            for gi = 1:size(groupInfo30,1)
                idxGroup = groupInfo30{gi,1};
                gLabel   = groupInfo30{gi,2};
                gCorrDir = groupInfo30{gi,3};
                gBehDir  = groupInfo30{gi,4};
                gWaveDir = groupInfo30{gi,5};

                if isempty(idxGroup)
                    continue;
                end

                corrFigPath = "";
                rho = nan; pS = nan; r = nan; pP = nan;
                if numel(idxGroup) >= 3
                    x = xAll(idxGroup);
                    y = yAll(idxGroup);

                    outDir = fullfile(gCorrDir, metricName, chName, twName, gLabel);
                    mkdir_if_needed(outDir);

                    corrFigPath = fullfile(outDir, sprintf('corr_%s_%s_%s_%s.png', metricName, chName, twName, gLabel));
                    line1 = sprintf('%s | %s | %s | 30/30 | %s | n=%d', chName, twName, metricName, gLabel, numel(x));
                    make_corr_plot(corrFigPath, x, y, line1, xLabel, 'Total F ratio');

                    [rho, pS, r, pP] = compute_corrs(x, y);
                end

                behFigPath = "";
                counts = [behSummary.LowF(idxGroup), behSummary.MidF(idxGroup), behSummary.HighF(idxGroup)];
                if ~isempty(counts)
                    outDir = fullfile(gBehDir, metricName, chName, twName, gLabel);
                    mkdir_if_needed(outDir);

                    behFigPath = fullfile(outDir, sprintf('behavior_Fcount_%s_%s_%s_%s.png', metricName, chName, twName, gLabel));
                    titleStr = sprintf('Behavior F counts | 30/30 | %s | %s | %s | n=%d', metricName, chName, gLabel, size(counts,1));
                    make_behavior_scatter(behFigPath, counts, titleStr, meanSEShift);
                end

                waveFigPath = "";
                if ~isempty(idxGroup) && ~isempty(erpTimes)
                    outDir = fullfile(gWaveDir, metricName, chName, twName, gLabel);
                    mkdir_if_needed(outDir);

                    waveFigPath = fullfile(outDir, sprintf('wave_%s_%s_%s_%s.png', metricName, chName, twName, gLabel));

                    lowData  = squeeze(lowWaves(idxGroup,  c, :));
                    midData  = squeeze(midWaves(idxGroup,  c, :));
                    highData = squeeze(highWaves(idxGroup, c, :));

                    waveTitle = sprintf('Prediction ERP | 30/30 | %s | %s | %s | n=%d', metricName, chName, gLabel, size(lowData,1));
                    make_wave_plot(waveFigPath, erpTimes, lowData, midData, highData, waveTitle, waveXLim, timeWindows(tw,:));
                end

                sigFigPath = archive_sig_corr(corrFigPath, dirSigCorr, 'Split30', metricName, chName, twName, gLabel, pS, pP);
                sigAny = strlength(string(sigFigPath)) > 0;

                corrSummary = [corrSummary; {string(chName), string(twName), string(metricName), ...
                    "Split30", string(gLabel), numel(idxGroup), rho, pS, r, pP, ...
                    sigAny, string(sigFigPath), ...
                    string(corrFigPath), string(behFigPath), string(waveFigPath)}]; %#ok<AGROW>
            end

        end
    end
end

%% =========================
% 8) 输出表格
% ==========================
subjectMetricTable = struct2table(subjectMetricRows);

metricFile = fullfile(dirTables, 'subject_metric_summary.xlsx');
writetable(subjectMetricTable, metricFile, 'Sheet', 'subject_metric_summary');

corrFile = fullfile(dirTables, 'correlation_summary.xlsx');
writetable(corrSummary, corrFile, 'Sheet', 'correlation_summary');

behFile = fullfile(dirTables, 'behavior_subject_summary.xlsx');
writetable(behSummary, behFile, 'Sheet', 'behavior_subject_summary');

erpFile = fullfile(dirTables, 'erp_subject_summary.xlsx');
writetable(erpSummary, erpFile, 'Sheet', 'erp_subject_summary');

fprintf('\n=== DONE ===\n');
fprintf('结果目录：%s\n', resultRoot);
fprintf('bin_check_summary.xlsx：%s\n', dirBinCheck);
fprintf('其他表格：%s\n', dirTables);
fprintf('显著相关汇总：%s\n', dirSigCorr);

%% =========================
% 局部函数
% ==========================

function mkdir_if_needed(d)
if ~exist(d, 'dir')
    mkdir(d);
end
end

function x = to_numeric_vector(v)
if isnumeric(v)
    x = double(v(:));
    return;
end

if iscell(v)
    x = nan(numel(v),1);
    for i = 1:numel(v)
        x(i) = scalar_to_double(v{i});
    end
    return;
end

if isstring(v) || ischar(v)
    s = string(v);
    x = nan(numel(s),1);
    for i = 1:numel(s)
        x(i) = scalar_to_double(s(i));
    end
    return;
end

error('Unsupported input type in to_numeric_vector().');
end

function x = scalar_to_double(v)
if isnumeric(v)
    x = double(v);
    return;
end
s = string(v);
s = strtrim(s);
s = regexprep(s, '[^\d\.\-]+', '');
if strlength(s) == 0
    x = nan;
else
    x = str2double(s);
end
end

function [sumF, sumJ, note] = sum_FJ_for_money_group(behSubject, behMoney, behResp, behTimes, sid, moneyGroup)
sumF = 0;
sumJ = 0;
missing = strings(0,1);

for m = 1:numel(moneyGroup)
    amt = round(moneyGroup(m), 3);

    maskF = (behSubject == sid) & (behMoney == amt) & (behResp == "F");
    maskJ = (behSubject == sid) & (behMoney == amt) & (behResp == "J");

    if ~any(maskF)
        missing(end+1) = sprintf('%g:F', amt); %#ok<AGROW>
    else
        sumF = sumF + sum(behTimes(maskF), 'omitnan');
    end

    if ~any(maskJ)
        missing(end+1) = sprintf('%g:J', amt); %#ok<AGROW>
    else
        sumJ = sumJ + sum(behTimes(maskJ), 'omitnan');
    end
end

if isempty(missing)
    note = "";
else
    note = "Missing " + strjoin(missing, ',');
    sumF = nan_if_missing_group(sumF, missing, "F", moneyGroup);
    sumJ = nan_if_missing_group(sumJ, missing, "J", moneyGroup);
end
end

function out = nan_if_missing_group(currentValue, missingList, tag, moneyGroup)
needNan = false;
for m = 1:numel(moneyGroup)
    key = sprintf('%g:%s', round(moneyGroup(m),3), tag);
    if any(strcmp(missingList, key))
        needNan = true;
        break;
    end
end

if needNan
    out = nan;
else
    out = currentValue;
end
end

function c = flatten_to_strings(x)
if iscell(x)
    c = {};
    for i = 1:numel(x)
        xi = x{i};
        if iscell(xi)
            ci = flatten_to_strings(xi);
            c = [c, ci]; %#ok<AGROW>
        else
            c{end+1} = char(string(xi)); %#ok<AGROW>
        end
    end
elseif isstring(x)
    c = cellstr(x(:))';
elseif ischar(x)
    c = {x};
else
    c = {char(string(x))};
end
end

function num = extract_first_number(txt)
txt = char(string(txt));
txt = strtrim(txt);
tokens = regexp(txt, '[-+]?\d*\.?\d+', 'match');
if isempty(tokens)
    num = nan;
    return;
end
num = str2double(tokens{end});
end

function [rho, pS, r, pP] = compute_corrs(x, y)
x = x(:);
y = y(:);

ok = ~isnan(x) & ~isnan(y);
x = x(ok);
y = y(ok);

if numel(x) < 3 || numel(unique(x)) < 2 || numel(unique(y)) < 2
    rho = nan; pS = nan; r = nan; pP = nan;
    return;
end

[rho, pS] = corr(x, y, 'Type', 'Spearman', 'Rows', 'complete');
[r,   pP] = corr(x, y, 'Type', 'Pearson',  'Rows', 'complete');
end

function make_corr_plot(figPath, x, y, line1, xLabel, yLabel)
x = x(:);
y = y(:);
ok = ~isnan(x) & ~isnan(y);
x = x(ok);
y = y(ok);

[rho, pS, r, pP] = compute_corrs(x, y);

fig = figure('Visible','off', 'Color','w', 'Position',[100 100 700 560]);
hold on;

scatter(x, y, 52, 'filled', ...
    'MarkerFaceColor', [0.12 0.45 0.75], ...
    'MarkerFaceAlpha', 0.75);

if numel(unique(x)) >= 2
    xfit = linspace(min(x), max(x), 200)';
    pp = polyfit(x, y, 1);
    yfit = polyval(pp, xfit);
    plot(xfit, yfit, 'r-', 'LineWidth', 2);
end

grid on; box on;
xlabel(xLabel, 'FontSize', 11);
ylabel(yLabel, 'FontSize', 11);

title({ ...
    line1, ...
    sprintf('Spearman: rho = %.4f, p = %.4f', rho, pS), ...
    sprintf('Pearson: r = %.4f, p = %.4f', r, pP) ...
    }, 'Interpreter','none', 'FontSize', 11);

save_figure(fig, figPath);
close(fig);
end

function make_behavior_scatter(figPath, countsMat, titleStr, meanSEShift)
if isempty(countsMat)
    return;
end

fig = figure('Visible','off', 'Color','w', 'Position',[100 100 680 520]);
hold on;

xpos = [1 2 3];
jitWidth = 0.12;

% 仅行为图颜色
colors = [
    0 0 0;   % Low 黑
    1 0 0;   % Mid 红
    0 0 1    % High 蓝
];

for k = 1:3
    y = countsMat(:,k);
    x = xpos(k) + (rand(size(y)) - 0.5) * 2 * jitWidth;
    scatter(x, y, 36, 'filled', ...
        'MarkerFaceColor', colors(k,:), ...
        'MarkerFaceAlpha', 0.65);
end

mu = mean(countsMat, 1, 'omitnan');
se = std(countsMat, 0, 1, 'omitnan') ./ sqrt(sum(~isnan(countsMat), 1));

errorbar(xpos + meanSEShift, mu, se, ...
    'ks', 'LineWidth', 1.6, 'MarkerSize', 7, ...
    'MarkerFaceColor', 'k', 'CapSize', 9);

xlim([0.5 3.5]);
xticks([1 2 3]);
xticklabels({'Low','Mid','High'});
ylabel('F count', 'FontSize', 11);
title(titleStr, 'Interpreter','none', 'FontSize', 11);
grid on; box on;

save_figure(fig, figPath);
close(fig);
end

function make_wave_plot(figPath, times, lowData, midData, highData, titleStr, xlimRange, twRange)
if isempty(lowData) || isempty(midData) || isempty(highData)
    return;
end

if isvector(lowData),  lowData  = lowData(:)';  end
if isvector(midData),  midData  = midData(:)';  end
if isvector(highData), highData = highData(:)'; end

[mLow,  seLow]  = mean_sem(lowData);
[mMid,  seMid]  = mean_sem(midData);
[mHigh, seHigh] = mean_sem(highData);

fig = figure('Visible','off', 'Color','w', 'Position',[100 100 820 560]);
hold on;

allY = [mLow-seLow, mLow+seLow, mMid-seMid, mMid+seMid, mHigh-seHigh, mHigh+seHigh];
ymin = min(allY, [], 'omitnan');
ymax = max(allY, [], 'omitnan');
if isempty(ymin) || isempty(ymax) || isnan(ymin) || isnan(ymax)
    ymin = -5; ymax = 5;
end

hWin = patch([twRange(1) twRange(2) twRange(2) twRange(1)], ...
             [ymin ymin ymax ymax], ...
             [0.92 0.92 0.92], ...
             'EdgeColor', 'none', ...
             'FaceAlpha', 0.5, ...
             'DisplayName', 'Window');

% Low = 黑, Mid = 红, High = 蓝
hLow  = plot_with_sem(times, mLow,  seLow,  [0 0 0], 'Low');
hMid  = plot_with_sem(times, mMid,  seMid,  [1 0 0], 'Mid');
hHigh = plot_with_sem(times, mHigh, seHigh, [0 0 1], 'High');

xline(0, 'k--', 'LineWidth', 1.2);
yline(0, 'k:',  'LineWidth', 1.0);

xlim(xlimRange);
xlabel('Time (ms)', 'FontSize', 11);
ylabel('Amplitude (\muV)', 'FontSize', 11);
title(titleStr, 'Interpreter','none', 'FontSize', 11);
legend([hWin, hLow, hMid, hHigh], {'Window','Low','Mid','High'}, 'Location','best');
grid on; box on;

save_figure(fig, figPath);
close(fig);
end

function hLine = plot_with_sem(times, m, se, colorVal, labelTxt)
x = times(:)';
y1 = m - se;
y2 = m + se;

fill([x fliplr(x)], [y1 fliplr(y2)], colorVal, ...
    'FaceAlpha', 0.18, ...
    'EdgeColor', 'none', ...
    'HandleVisibility', 'off');

hLine = plot(x, m, ...
    'Color', colorVal, ...
    'LineWidth', 2.0, ...
    'DisplayName', labelTxt);
end

function [m, se] = mean_sem(data)
m = mean(data, 1, 'omitnan');
n = sum(~isnan(data), 1);
sd = std(data, 0, 1, 'omitnan');
se = sd ./ sqrt(n);
se(n==0) = nan;
end

function [idxLow, idxHigh] = split_exact_halves(xAll, idxBase)
x = xAll(idxBase);
[~, order] = sort(x, 'ascend');
idxSorted = idxBase(order);

n = numel(idxSorted);
nHalf = floor(n / 2);

if nHalf < 1
    idxLow = [];
    idxHigh = [];
    return;
end

idxLow  = idxSorted(1:nHalf);
idxHigh = idxSorted(end-nHalf+1:end);
end

function [idxLow, idxHigh] = split_top_bottom_30(xAll, idxBase)
x = xAll(idxBase);
[~, order] = sort(x, 'ascend');
idxSorted = idxBase(order);

n = numel(idxSorted);
nTail = floor(n * 0.30);

if nTail < 1
    idxLow = [];
    idxHigh = [];
    return;
end

idxLow  = idxSorted(1:nTail);
idxHigh = idxSorted(end-nTail+1:end);
end

function S = make_subject_metric_rows(subjectIDs, chName, twName, metricName, xAll, ratioAll, lowF, midF, highF, baseValid)
n = numel(subjectIDs);
S = repmat(struct( ...
    'SubjectID', [], ...
    'Channel', "", ...
    'TimeWindow', "", ...
    'Metric', "", ...
    'AbsHighMinusLow', [], ...
    'TotalFRatio', [], ...
    'LowF', [], ...
    'MidF', [], ...
    'HighF', [], ...
    'IncludedBaseAnalysis', []), n, 1);

for i = 1:n
    S(i).SubjectID = subjectIDs(i);
    S(i).Channel = string(chName);
    S(i).TimeWindow = string(twName);
    S(i).Metric = string(metricName);
    S(i).AbsHighMinusLow = xAll(i);
    S(i).TotalFRatio = ratioAll(i);
    S(i).LowF = lowF(i);
    S(i).MidF = midF(i);
    S(i).HighF = highF(i);
    S(i).IncludedBaseAnalysis = baseValid(i);
end
end

function save_figure(figHandle, figPath)
[folderPath,~,~] = fileparts(figPath);
mkdir_if_needed(folderPath);

try
    exportgraphics(figHandle, figPath, 'Resolution', 300);
catch
    saveas(figHandle, figPath);
end
end

function sigFigPath = archive_sig_corr(srcFigPath, sigRoot, analysisType, metricName, chName, twName, groupLabel, pS, pP)
sigFigPath = "";

if isempty(srcFigPath)
    return;
end

srcFigPath = char(string(srcFigPath));
if ~exist(srcFigPath, 'file')
    return;
end

sigBySpearman = ~isnan(pS) && (pS < 0.05);
sigByPearson  = ~isnan(pP) && (pP < 0.05);

if ~(sigBySpearman || sigByPearson)
    return;
end

dstDir = fullfile(sigRoot, char(string(analysisType)), char(string(metricName)), ...
                  char(string(chName)), char(string(twName)), char(string(groupLabel)));
mkdir_if_needed(dstDir);

[~, name, ext] = fileparts(srcFigPath);
sigFigPath = fullfile(dstDir, [name ext]);

copyfile(srcFigPath, sigFigPath);
end