# 诚实行为脑电

## 项目结构

- `./rawdata/`：`.cnt`格式原始脑电数据，分三种条件（低、中、高）
- `./doc/`：项目相关文档
- `./output/`：中间过程文件
  - 以被试为子文件夹
- `./result/`：结果数据
- `./image/`：非数据结果图片

## 实验设计

### trigger规则

*待补充*

## analytical procedure

### 运行环境

- MATLAB

确保安装以下工具箱：

- Fieldtrip
- EEGLAB2025
  - ERPLAB12.10
  - ICLabel
  - clean_rawdata
  - neuroscanio1.8

### 常规流程

- 读取每个被试所有条件的数据，合并数据
- 剔除无用电极
- 降采样到1000Hz
- 0.05-30Hz带通滤波
- 剔除坏导
- 使用M1、M2重参考
- 增加电极模板
- 在连续数据上进行ICA，用IClabel剔除伪迹成分
- 提取epoch
  - **重要**：需要的epoch有哪些？使用哪个 `bin_list`？
- 手动计算基准基线
  - 第一个event的 `[-500, 0]`为基准基线
- 手动进行基线校正
- epoch伪迹识别
- 绘图，确定目标latency
- 提取ERP成分，统计检验

### 机器学习

- 确定分类目标
  - 哪个事件？哪种类别？
- 特征提取
- 选择分类算法
