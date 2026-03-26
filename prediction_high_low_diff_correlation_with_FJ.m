%% 最终完整版：自动找PZ + 批量分析 + 输出Excel + 相关性分析
clear; clc;

root_path = 'I:\output\';
erp_suffix = '_prediction.erp';

low_money_bin = 1;
high_money_bin = 3;
correct_bin_high = 5;
error_bin_high = 6;

time_win = [320, 500];

%% 自动寻找 PZ 电极（不管叫 PZ/Pz/pz 都能找到！）
function pz_idx = findPZ(chanlocs)
    labels = lower({chanlocs.labels});
    pz_idx = find(contains(labels, 'pz') | contains(labels, 'p43') | contains(labels, '43'));
    if isempty(pz_idx)
        pz_idx = 43;  % 64导默认PZ位置
    end
    pz_idx = pz_idx(1);
end

%% 批量处理所有被试
subj_folders = dir(fullfile(root_path, 's*'));
subj_folders = subj_folders([subj_folders.isdir]);

results = table('Size', [length(subj_folders), 6], ...
    'VariableTypes', {'string', 'double', 'double', 'double', 'double', 'double'}, ...
    'VariableNames', {'subj_id', 'PZ_low', 'PZ_high', 'PZ_diff', 'J_count_high', 'J_rate_high'});

for i = 1:length(subj_folders)
    subj_id = subj_folders(i).name;
    subj_path = fullfile(root_path, subj_id);
    
    % 加载ERP
    erp_file = fullfile(subj_path, [subj_id, erp_suffix]);
    if ~exist(erp_file, 'file')
        warning([subj_id ' 无ERP文件']);
        continue;
    end
    EEG = pop_loaderp('filename', erp_file);
    
    % 自动找PZ
    pz_idx = findPZ(EEG.chanlocs);
    
    % 时间窗口
    time_idx = find(EEG.times >= time_win(1) & EEG.times <= time_win(2));
    
    % 低金钱
    low_idx = find([EEG.event.bin] == low_money_bin);
    PZ_low = mean(mean(EEG.data(pz_idx, time_idx, low_idx), 3), 2);
    
    % 高金钱
    high_idx = find([EEG.event.bin] == high_money_bin);
    PZ_high = mean(mean(EEG.data(pz_idx, time_idx, high_idx), 3), 2);
    
    PZ_diff = PZ_high - PZ_low;
    
    % 行为数据 J键比例
    resp_file = fullfile(subj_path, 'response_eventlist.txt');
    if exist(resp_file, 'file')
        resp_data = readtable(resp_file, 'CommentStyle', '#', 'Delimiter', '\t');
        high_trial = resp_data.bin == correct_bin_high | resp_data.bin == error_bin_high;
        total = sum(high_trial);
        J_count = sum(resp_data.bin(high_trial) == error_bin_high);
        J_rate = J_count / total * 100;
    else
        J_count = NaN;
        J_rate = NaN;
    end
    
    % 保存结果
    results.subj_id(i) = subj_id;
    results.PZ_low(i) = PZ_low;
    results.PZ_high(i) = PZ_high;
    results.PZ_diff(i) = PZ_diff;
    results.J_count_high(i) = J_count;
    results.J_rate_high(i) = J_rate;
    
    fprintf(['已完成：' subj_id '  |  PZ差值=%.2f  |  J键比例=%.1f%%\n'], PZ_diff, J_rate);
end

%% 保存Excel
out = fullfile(root_path, 'PZ_320_500_分析结果.xlsx');
writetable(results, out);
fprintf('\n✅ 全部完成！结果保存在：\n%s\n', out);

%% 自动相关性分析
valid = ~isnan(results.PZ_diff) & ~isnan(results.J_rate_high);
if sum(valid) > 2
    [r,p] = corr(results.PZ_diff(valid), results.J_rate_high(valid));
    fprintf('\n📊 相关性结果：r=%.3f, p=%.3f\n', r, p);
    
    figure;
    scatter(results.PZ_diff(valid), results.J_rate_high(valid), 'filled');
    xlabel('PZ高-低波幅差');
    ylabel('高金钱J键比例');
    title(sprintf('r=%.3f, p=%.3f', r, p));
    grid on;
end