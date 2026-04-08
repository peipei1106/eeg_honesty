clc;clear;
load('C:\Users\AMLab\Desktop\result1\matlab.mat')
saveRoot = 'C:\Users\AMLab\Desktop\result1\average'; % 结果保存根目录
behaviorFile = 'C:\Users\AMLab\Desktop\result1\judge_condition.xlsx';
alpha = 0.05; % 显著性阈值

%% 2. 行为数据计算（带金钱筛选与 ID 匹配）
fprintf('正在计算行为比例...\n');
behTable = readtable(behaviorFile);
targetMoney = [0.01, 0.02, 0.03, 0.1, 0.2, 0.3, 1, 2, 3];

fProportionsTable = table(subjectIDs(:), zeros(length(subjectIDs), 1), ...
    'VariableNames', {'SubjectID', 'F_Ratio'});

for i = 1:length(subjectIDs)
    subID = subjectIDs(i);
    subData = behTable(behTable{:, 1} == subID, :);
    if ~isempty(subData)
        % 金钱筛选 (第 2 列)
        moneyMask = ismember(round(subData{:, 2}, 2), targetMoney);
        filteredData = subData(moneyMask, :);
        if ~isempty(filteredData)
            % F 比例计算 (第 3, 4 列)
            isF = strcmp(strtrim(filteredData{:, 3}), 'F');
            fProportionsTable.F_Ratio(i) = sum(filteredData{isF, 4}) / sum(filteredData{:, 4});
        else
            fProportionsTable.F_Ratio(i) = NaN;
        end
    else
        fProportionsTable.F_Ratio(i) = NaN;
    end
end

%% 3. 分组相关分析、绘图与自动分类保存
fprintf('开始分析并保存结果...\n');
groupLabels = {'high_50', 'low_50'};

for c = 1:7
    for tw = 1:3
        twLabels = {'Time_320_500ms', 'Time_350_500ms', 'Time_380_500ms'};
load("average_results.mat");
        % 提取当前电极/时间窗数据
        x_all = finalResults(:, c, tw);
        y_all = fProportionsTable.F_Ratio;
        validIdx = ~isnan(x_all) & ~isnan(y_all);
        x_valid = x_all(validIdx);
        y_valid = y_all(validIdx);
        
        % if isempty(x_valid), continue; end
        
        % 独立中值分组
        midVal = median(x_valid);
        masks = { (x_valid >= midVal), (x_valid < midVal) };
        
        for g = 1:2
            x = x_valid(masks{g});
            y = y_valid(masks{g});
            if length(x) < 3, continue; end 
            
            % 统计计算
            [r_p, p_p] = corr(x, y, 'Type', 'Pearson');
            [r_s, p_s] = corr(x, y, 'Type', 'Spearman');
            
            % --- 绘图 ---
            figTitle = sprintf('%s_%s_%s', chanNames{c}, twLabels{tw}, groupLabels{g});
            fig = figure('Color', 'w', 'Name', figTitle, 'Visible', 'off'); % 建议设为 off，后台保存
            hold on;
            
            % 绘制线性回归与 95% 置信区间
            mdl = fitlm(x, y);
            x_plot = linspace(min(x), max(x), 100)';
            [y_pred, y_ci] = predict(mdl, x_plot);
            fill([x_plot; flipud(x_plot)], [y_ci(:,1); flipud(y_ci(:,2))], ...
                 [0.8 0.8 0.8], 'EdgeColor', 'none', 'FaceAlpha', 0.4);
            scatter(x, y, 80, 'filled', 'MarkerFaceColor', [0.15 0.5 0.8], 'MarkerFaceAlpha', 0.7);
            plot(x_plot, y_pred, 'r', 'LineWidth', 2);
            
            % 标题设置
            fullTitle = { ...
                sprintf('%s | %s | %s', chanNames{c}, twLabels{tw}, groupLabels{g}), ...
                sprintf('Pearson: r=%.4f, p=%.4f', r_p, p_p), ...
                sprintf('Spearman: rho=%.4f, p=%.4f', r_s, p_s) ...
            };
            title(fullTitle, 'Interpreter', 'none', 'FontSize', 10);
            xlabel('Average Amplitude (\muV)'); ylabel('F-Ratio'); grid on;
            
            % --- 关键：自动创建路径并分类保存 ---
            % 判断显著性 (只要 Pearson 显著就进 sig 文件夹，也可根据需要修改)
            if p_s < alpha
                statusFolder = 'sig';
            else
                statusFolder = 'nonsig';
            end
            
            % 构建保存路径: \peak\sig\电极点\分组\
            targetDir = fullfile(saveRoot, statusFolder, chanNames{c}, groupLabels{g});
            
            % 如果文件夹不存在则创建
            if ~exist(targetDir, 'dir')
                mkdir(targetDir);
            end
            
            % 保存图片
            saveas(fig, fullfile(targetDir, [figTitle, '.png']));
            
            % 关闭画布释放内存
            close(fig);
        end
    end
end

fprintf('所有结果已分类保存至: %s\n', saveRoot);