clc; clear;

%% =========================================================
%  路径设置（先确认这两行）
%  =========================================================
baseDir = 'I:\output';
listFile = fullfile(baseDir, 'outcome_erp_list_50.txt');
behaviorFile = 'I:\output\All participants'' FJ key press data across all monetary conditions.xlsx';

%% =========================================================
%  输出文件夹
%  =========================================================
outputDir = fullfile(baseDir, 'Outcome_CorrectMinusError_Fratio_Correlation');
allPlotDir = fullfile(outputDir, 'All_Correlation_Plots');
sigPlotDir = fullfile(outputDir, 'Significant_Correlation_Plots');

if ~exist(outputDir, 'dir'); mkdir(outputDir); end
if ~exist(allPlotDir, 'dir'); mkdir(allPlotDir); end
if ~exist(sigPlotDir, 'dir'); mkdir(sigPlotDir); end

%% =========================================================
%  显著图保存规则
%  'either'   = Spearman或Pearson任一显著即单独保存
%  'both'     = 两者都显著才单独保存
%  'spearman' = 只看Spearman
%  'pearson'  = 只看Pearson
%  =========================================================
alpha = 0.05;
sigSaveMode = 'either';

%% =========================================================
%  读取纳入被试列表
%  从 *_outcome.erp 提取被试编号，避免路径里 s1 重复匹配
%  =========================================================
fileContent = fileread(listFile);
tokens = regexp(fileContent, 's(\d+)_outcome\.erp', 'tokens');
subjectIDs = cellfun(@(x) str2double(x{1}), tokens);
subjectIDs = unique(subjectIDs, 'stable');

nSub = length(subjectIDs);

%% =========================================================
%  ERP 参数设置
%  =========================================================
chanIdx = [10, 19];
chanNames = {'Fz', 'FCz'};

% Correct / Error bins
condCorrect = [1, 2, 3, 7, 8, 9];
condError   = [4, 5, 6, 10, 11, 12];

% 时间窗（毫秒）
timeWinMS = [250, 460];
twName = '250-460ms';

% 结果矩阵：每个被试 × 每个电极
meanAmpResults = NaN(nSub, length(chanIdx));
negPeakResults = NaN(nSub, length(chanIdx));

%% =========================================================
%  循环提取 ERP 指标
%  Correct - Error
%  =========================================================
for i = 1:nSub
    subID = subjectIDs(i);
    subStr = ['s', num2str(subID)];
    filePath = fullfile(baseDir, subStr, [subStr, '_outcome.erp']);
    
    if exist(filePath, 'file')
        fprintf('正在处理被试: %s\n', subStr);
        
        S = load(filePath, '-mat');
        ERP = S.ERP;
        data = ERP.bindata;   % 通道 × 时间点 × bin
        times = ERP.times;    % 毫秒
        
        % 用 ERP.times 定位时间窗
        timeIdx = times >= timeWinMS(1) & times <= timeWinMS(2);
        if ~any(timeIdx)
            warning('被试 %s 未找到 %d-%d ms 时间窗。', ...
                subStr, timeWinMS(1), timeWinMS(2));
            continue;
        end
        
        % Correct - Error
        correctMean = mean(data(:, :, condCorrect), 3);
        errorMean   = mean(data(:, :, condError), 3);
        diffWaveAll = correctMean - errorMean;
        
        % Fz / FCz 提取平均波幅与负向peak
        for c = 1:length(chanIdx)
            currentChanData = diffWaveAll(chanIdx(c), :);
            seg = currentChanData(timeIdx);
            seg = seg(~isnan(seg));
            
            if ~isempty(seg)
                % 平均波幅
                meanAmpResults(i, c) = mean(seg);
                % 负向peak（最小值）
                negPeakResults(i, c) = min(seg);
            end
        end
    else
        warning('文件未找到: %s', filePath);
    end
end

%% =========================================================
%  ERP 汇总表（每个被试一行）
%  =========================================================
erpTbl = table(subjectIDs(:), ...
    meanAmpResults(:,1), negPeakResults(:,1), ...
    meanAmpResults(:,2), negPeakResults(:,2), ...
    'VariableNames', {'SubjectID', 'Fz_meanAmp', 'Fz_negPeak', 'FCz_meanAmp', 'FCz_negPeak'});

%% =========================================================
%  读取行为数据
%  表的前4列依次是：
%  1 Subject
%  2 money
%  3 judgment.RESP
%  4 judgment.RESP times
%  =========================================================
try
    behavTbl = readtable(behaviorFile, 'VariableNamingRule', 'preserve');
catch
    behavTbl = readtable(behaviorFile);
end

subjCol = behavTbl{:,1};
moneyCol = behavTbl{:,2};
respCol = behavTbl{:,3};
respTimesCol = behavTbl{:,4};

% ---- Subject 转数值 ----
if isnumeric(subjCol)
    behavSubject = subjCol;
else
    behavSubject = str2double(string(subjCol));
end

% ---- money 转数值 ----
if isnumeric(moneyCol)
    behavMoney = moneyCol;
else
    behavMoney = str2double(string(moneyCol));
end

% ---- RESP 转为大写字符串 ----
behavResp = upper(strtrim(string(respCol)));

% ---- RESP times 转数值 ----
if isnumeric(respTimesCol)
    behavRespTimes = respTimesCol;
else
    behavRespTimes = str2double(string(respTimesCol));
end

%% =========================================================
%  行为筛选：
%  1) 只保留纳入被试
%  2) 只保留 0.01 0.02 0.03 0.1 0.2 0.3 1 2 3
%  3) 只保留 F / J
%  =========================================================
allowedMoney = [0.01, 0.02, 0.03, 0.1, 0.2, 0.3, 1, 2, 3];

% 为避免浮点误差，统一 round 到 3 位
behavMoneyRound = round(behavMoney, 3);
allowedMoneyRound = round(allowedMoney, 3);

keepRows = ismember(behavSubject, subjectIDs) & ...
           ismember(behavMoneyRound, allowedMoneyRound) & ...
           ismember(behavResp, ["F","J"]);

behavSubject = behavSubject(keepRows);
behavMoney = behavMoney(keepRows); %#ok<NASGU>
behavResp = behavResp(keepRows);
behavRespTimes = behavRespTimes(keepRows);

%% =========================================================
%  计算每个被试的 F_total, J_total, F_ratio
%  F_ratio = F / (F + J)
%  =========================================================
F_total = NaN(nSub, 1);
J_total = NaN(nSub, 1);
F_ratio = NaN(nSub, 1);

for i = 1:nSub
    sid = subjectIDs(i);
    idxSub = (behavSubject == sid);
    
    fSum = sum(behavRespTimes(idxSub & behavResp == "F"), 'omitnan');
    jSum = sum(behavRespTimes(idxSub & behavResp == "J"), 'omitnan');
    
    F_total(i) = fSum;
    J_total(i) = jSum;
    
    if (fSum + jSum) > 0
        F_ratio(i) = fSum / (fSum + jSum);
    else
        F_ratio(i) = NaN;
    end
end

behavSummaryTbl = table(subjectIDs(:), F_total, J_total, F_ratio, ...
    'VariableNames', {'SubjectID', 'F_total', 'J_total', 'F_ratio'});

%% =========================================================
%  合并 ERP 与行为表
%  只有两边都存在的被试进入最终分析
%  =========================================================
analysisTbl = innerjoin(erpTbl, behavSummaryTbl, 'Keys', 'SubjectID');

%% =========================================================
%  保存中间结果
%  =========================================================
erpTbl_export = erpTbl;
behavSummaryTbl_export = behavSummaryTbl;
analysisTbl_export = analysisTbl;

erpVars = {'Fz_meanAmp','Fz_negPeak','FCz_meanAmp','FCz_negPeak'};
for k = 1:numel(erpVars)
    erpTbl_export.(erpVars{k}) = round(erpTbl_export.(erpVars{k}), 4);
    analysisTbl_export.(erpVars{k}) = round(analysisTbl_export.(erpVars{k}), 4);
end

behavVars = {'F_total','J_total','F_ratio'};
for k = 1:numel(behavVars)
    behavSummaryTbl_export.(behavVars{k}) = round(behavSummaryTbl_export.(behavVars{k}), 4);
    analysisTbl_export.(behavVars{k}) = round(analysisTbl_export.(behavVars{k}), 4);
end

writetable(erpTbl_export, fullfile(outputDir, 'ERP_metrics_correct_minus_error.csv'));
writetable(behavSummaryTbl_export, fullfile(outputDir, 'Behavior_F_ratio_summary.csv'));
writetable(analysisTbl_export, fullfile(outputDir, 'ERP_Behavior_merged_for_correlation.csv'));

save(fullfile(outputDir, 'ERP_Behavior_results.mat'), ...
    'subjectIDs', 'erpTbl', 'behavSummaryTbl', 'analysisTbl', ...
    'meanAmpResults', 'negPeakResults', 'chanIdx', 'chanNames', ...
    'condCorrect', 'condError', 'timeWinMS');

%% =========================================================
%  相关分析与作图
%  先 Spearman，后 Pearson
%  图上显示三行文字：
%  1) 图名
%  2) Spearman
%  3) Pearson
%
%  拟合线与95%CI：使用线性模型 fitlm
%  =========================================================
metricNames = {'Fz_meanAmp', 'Fz_negPeak', 'FCz_meanAmp', 'FCz_negPeak'};
figureTitles = { ...
    'Outcome Correct-Error | Fz | Mean Amplitude | 250-460 ms', ...
    'Outcome Correct-Error | Fz | Negative Peak | 250-460 ms', ...
    'Outcome Correct-Error | FCz | Mean Amplitude | 250-460 ms', ...
    'Outcome Correct-Error | FCz | Negative Peak | 250-460 ms'};

yLabels = { ...
    'Mean amplitude (\muV)', ...
    'Negative peak (\muV)', ...
    'Mean amplitude (\muV)', ...
    'Negative peak (\muV)'};

spearmanR = NaN(length(metricNames),1);
spearmanP = NaN(length(metricNames),1);
pearsonR  = NaN(length(metricNames),1);
pearsonP  = NaN(length(metricNames),1);
validN    = NaN(length(metricNames),1);
sigFlag   = false(length(metricNames),1);

for k = 1:length(metricNames)
    metric = metricNames{k};
    figTitle = figureTitles{k};
    
    x = analysisTbl.F_ratio;
    y = analysisTbl.(metric);
    
    validIdx = ~isnan(x) & ~isnan(y);
    xValid = x(validIdx);
    yValid = y(validIdx);
    nValid = sum(validIdx);
    validN(k) = nValid;
    
    % -------- Spearman --------
    if nValid >= 3
        [rho_s, p_s] = corr(xValid, yValid, 'Type', 'Spearman');
    else
        rho_s = NaN;
        p_s = NaN;
        warning('%s: 有效被试数不足 3，Spearman 无法稳定计算。', metric);
    end
    
    % -------- Pearson --------
    if nValid >= 3
        [r_p, p_p] = corr(xValid, yValid, 'Type', 'Pearson');
    else
        r_p = NaN;
        p_p = NaN;
        warning('%s: 有效被试数不足 3，Pearson 无法稳定计算。', metric);
    end
    
    spearmanR(k) = rho_s;
    spearmanP(k) = p_s;
    pearsonR(k) = r_p;
    pearsonP(k) = p_p;
    
    % -------- 判定是否额外保存到显著文件夹 --------
    switch lower(sigSaveMode)
        case 'either'
            isSig = (p_s < alpha) || (p_p < alpha);
        case 'both'
            isSig = (p_s < alpha) && (p_p < alpha);
        case 'spearman'
            isSig = (p_s < alpha);
        case 'pearson'
            isSig = (p_p < alpha);
        otherwise
            isSig = (p_s < alpha) || (p_p < alpha);
    end
    sigFlag(k) = isSig;
    
    % -------- 作图 --------
    fig = figure('Color', 'w', 'Position', [100, 100, 780, 600]);
    hold on;
    
    % 散点
    scatter(xValid, yValid, 60, 'filled');
    
    % 拟合线 + 95% CI（线性模型）
    if nValid >= 3 && numel(unique(xValid)) > 1
        mdl = fitlm(xValid, yValid);
        xx = linspace(min(xValid), max(xValid), 200)';
        [yPred, yCI] = predict(mdl, xx, 'Alpha', 0.05);
        
        % 先画 CI，再画拟合线，再画散点
        fill([xx; flipud(xx)], [yCI(:,1); flipud(yCI(:,2))], ...
             [0.85 0.85 0.85], 'EdgeColor', 'none', 'FaceAlpha', 0.45);
        plot(xx, yPred, 'LineWidth', 1.8);
        scatter(xValid, yValid, 60, 'filled');
    end
    
    xlabel('F ratio = F / (F + J)', 'FontSize', 12);
    ylabel(yLabels{k}, 'FontSize', 12);
    grid on;
    box off;
    
    % 三行图中文字
    infoText = sprintf('%s\nSpearman: \\rho = %.3f, p = %.4f\nPearson: r = %.3f, p = %.4f', ...
        figTitle, rho_s, p_s, r_p, p_p);
    
    text(0.03, 0.97, infoText, ...
        'Units', 'normalized', ...
        'VerticalAlignment', 'top', ...
        'HorizontalAlignment', 'left', ...
        'FontSize', 11, ...
        'BackgroundColor', 'w', ...
        'Margin', 6);
    
    % 可选：不另外设置title，避免和三行说明重复
    % title('');
    
    % 保存到“全部图”
    outFileAll = fullfile(allPlotDir, [metric, '_vs_Fratio.png']);
    try
        exportgraphics(fig, outFileAll, 'Resolution', 300);
    catch
        saveas(fig, outFileAll);
    end
    
    % 显著图额外保存到“显著结果图”
    if isSig
        outFileSig = fullfile(sigPlotDir, [metric, '_vs_Fratio_SIGNIFICANT.png']);
        try
            exportgraphics(fig, outFileSig, 'Resolution', 300);
        catch
            saveas(fig, outFileSig);
        end
    end
    
    close(fig);
end

%% =========================================================
%  保存相关分析结果表
%  =========================================================
corrTbl = table(metricNames(:), validN, ...
    spearmanR, spearmanP, ...
    pearsonR, pearsonP, ...
    sigFlag, ...
    'VariableNames', {'Metric', 'N', 'Spearman_rho', 'Spearman_p', ...
                      'Pearson_r', 'Pearson_p', 'SavedToSignificantFolder'});

corrTblExport = corrTbl;
corrTblExport.Spearman_rho = round(corrTblExport.Spearman_rho, 4);
corrTblExport.Spearman_p   = round(corrTblExport.Spearman_p, 4);
corrTblExport.Pearson_r    = round(corrTblExport.Pearson_r, 4);
corrTblExport.Pearson_p    = round(corrTblExport.Pearson_p, 4);

writetable(corrTblExport, fullfile(outputDir, 'Correlation_results_Spearman_then_Pearson.csv'));
save(fullfile(outputDir, 'Correlation_results_Spearman_then_Pearson.mat'), 'corrTbl');

fprintf('\n全部完成！结果已保存到：\n%s\n', outputDir);
fprintf('全部相关图文件夹：\n%s\n', allPlotDir);
fprintf('显著相关图文件夹：\n%s\n', sigPlotDir);