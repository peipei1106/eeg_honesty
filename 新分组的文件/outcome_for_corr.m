clc;clear;
load('C:\Users\AMLab\Desktop\result2\matlab.mat')
saveRoot = 'C:\Users\AMLab\Desktop\result2\average'; % 结果保存根目录
behaviorFile = 'C:\Users\AMLab\Desktop\result2\judge_condition.xlsx';
alpha = 0.05; % 显著性阈值
targetMoney = [0.01, 0.02, 0.03, 0.1, 0.2, 0.3, 1, 2, 3];

%% 2. 行为数据计算 (保持金钱筛选逻辑)
behTable = readtable(behaviorFile);
fProportionsTable = table(subjectIDs(:), zeros(length(subjectIDs), 1), ...
    'VariableNames', {'SubjectID', 'F_Ratio'});

for i = 1:length(subjectIDs)
    subID = subjectIDs(i);
    subData = behTable(behTable{:, 1} == subID, :);
    if ~isempty(subData)
        moneyMask = ismember(round(subData{:, 2}, 2), targetMoney);
        filteredData = subData(moneyMask, :);
        if ~isempty(filteredData)
            isF = strcmp(strtrim(filteredData{:, 3}), 'F');
            fProportionsTable.F_Ratio(i) = sum(filteredData{isF, 4}) / sum(filteredData{:, 4});
        else
            fProportionsTable.F_Ratio(i) = NaN;
        end
    else
        fProportionsTable.F_Ratio(i) = NaN;
    end
end

%% 3. 分组相关分析 (核心修改：30% 分组逻辑)
fprintf('正在进行分析...\n');
% 文件夹命名也相应改为 30
for c = 1:2
    for tw = 1
        twLabels = {'Time_250_460ms'};
load("average_results.mat");
        % 提取当前电极/时间窗数据
        x_all = finalResults(:, c, tw);
        y_all = fProportionsTable.F_Ratio;
        validIdx = ~isnan(x_all) & ~isnan(y_all);
        x_valid = x_all(validIdx);
        y_valid = y_all(validIdx);
        
        % if isempty(x_valid), continue; end
            x = x_valid;
            y = y_valid;
            
            % 统计计算
            [r_p, p_p] = corr(x, y, 'Type', 'Pearson');
            [r_s, p_s] = corr(x, y, 'Type', 'Spearman');
            
            % --- 绘图 ---
            figTitle = sprintf('%s_%s', chanNames{c}, twLabels{tw});
            fig = figure('Color', 'w', 'Name', figTitle, 'Visible', 'off'); 
            hold on;
            
            % 拟合线与阴影 (保持专业绘图格式)
            mdl = fitlm(x, y);
            x_plot = linspace(min(x), max(x), 100)';
            [y_pred, y_ci] = predict(mdl, x_plot);
            fill([x_plot; flipud(x_plot)], [y_ci(:,1); flipud(y_ci(:,2))], ...
                 [0.8 0.8 0.8], 'EdgeColor', 'none', 'FaceAlpha', 0.4);
            scatter(x, y, 80, 'filled', 'MarkerFaceColor', [0.15 0.5 0.8], 'MarkerFaceAlpha', 0.7);
            plot(x_plot, y_pred, 'r', 'LineWidth', 2);
            
            % 标题
            fullTitle = { ...
                sprintf('%s | %s ', chanNames{c}, twLabels{tw}), ...
                sprintf('Pearson: r=%.4f, p=%.4f', r_p, p_p), ...
                sprintf('Spearman: rho=%.4f, p=%.4f', r_s, p_s) ...
            };
            title(fullTitle, 'Interpreter', 'none', 'FontSize', 10);
            xlabel('Peak Amplitude (\muV)'); ylabel('F-Ratio'); grid on;
            
            % --- 自动分类保存 ---
            if p_s < alpha
                statusFolder = 'sig';
            else
                statusFolder = 'nonsig';
            end
            
            % 构建保存路径：...\peak\sig\Fz\high_30\
            targetDir = fullfile(saveRoot, statusFolder, chanNames{c});
            if ~exist(targetDir, 'dir'), mkdir(targetDir); end
            
            saveas(fig, fullfile(targetDir, [figTitle, '.png']));
            close(fig);
        end
    end


fprintf('分析完成，结果已存入 %s 文件夹。\n', saveRoot);