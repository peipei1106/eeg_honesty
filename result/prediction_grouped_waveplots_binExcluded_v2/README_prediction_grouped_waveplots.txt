Prediction grouped waveform plots

模板来源：GERP_prediction.erp
subject_level_results：I:\output\prediction_grouped_final_320_350_380_binChecked\subject_level_results.xlsx
bin_check_summary：I:\output\prediction_grouped_final_320_350_380_binChecked\check_logs\bin_check_summary.xlsx
prediction ERP list：I:\output\prediction_erp_list.txt
GERP prediction template：I:\output\GERP_prediction.erp
排除bin检查失败被试：1

分组规则：
1) 指标：平均值 diff_avg = high - low
2) 电极：Fz, FCz, Cz, CPz, Pz, POz, Oz
3) 时间窗：320-500, 350-500, 380-500
4) split：50/50, 30/30
5) 每种 split 都画 LowGroup / HighGroup

prediction 三条件提取方式：
低金额 = bin 1
中金额 = bin 2
高金额 = bin 3

图的显示内容：
每张图都显示7个电极面板：Fz, FCz, Cz, CPz, Pz, Oz, POz
文件名里的 GroupBy_X 表示“按哪个电极分组”，不表示图里只画该电极。

输出文件夹结构：
result_root / 时间窗 / split / 各png图
另外保存 group_membership_log.xlsx 记录每个图对应的被试名单。
