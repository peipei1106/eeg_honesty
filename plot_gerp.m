%% Plotting configuration
threshold = 0.5;
output_path_root = './output/';
result_path_root = './result/';
channels = {'Fz', 'FCz', 'Cz', 'CPz', 'Pz', 'Oz', 'POz'}; % specify channels of interest, e.g., {'Fz', 'Cz', 'Pz'}
toi = [-200 1000];

if ~exist(result_path_root, 'dir')
    mkdir(result_path_root);
end

%% Event prediction

event = 'prediction';
GERP = get_plot_erp(event, output_path_root, threshold, {});
% If want to merge channels...
% GERP = pop_erpchanoperator(GERP, {'nch1 = (ch19+ch42+ch24)/3 label Avg_FzCzPz'});

% Figure 1
GERP_t = get_plot_erp(event, output_path_root, threshold, {'nb1 = (b1+b2+b3)/3 label 全条件'});
figure_name = sprintf('GERP_%s.png', event);
bins = 1;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

% Figure 2
GERP_t = GERP;
figure_name = sprintf('GERP_%s_金额.png', event);
bins = 1:3;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

%% Event outcome

event = 'outcome';

% Figure 3
GERP_t = get_plot_erp(event, output_path_root, threshold, {'nb1 = (b1+b2+b3+b4+b5+b6+b7+b8+b9+b10+b11+b12)/12 label 全条件'});
figure_name = sprintf('GERP_%s.png', event);
bins = 1;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

% Figure 4
GERP_t = get_plot_erp(event, output_path_root, threshold, {'nb1 = (b1+b2+b3+b4+b5+b6)/6 label 正面'; ...
                            'nb2 = (b7+b8+b9+b10+b11+b12)/6 label 反面'});
figure_name = sprintf('GERP_%s_结果.png', event);
bins = 1:2;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

% Figure 5
GERP_t = get_plot_erp(event, output_path_root, threshold, {'nb1 = (b1+b2+b3)/3 label 正面正确'; ...
                            'nb2 = (b4+b5+b6)/3 label 正面错误'; ...
                            'nb3 = (b7+b8+b9)/3 label 反面正确'; ...
                            'nb4 = (b10+b11+b12)/3 label 反面错误'});
figure_name = sprintf('GERP_%s_结果_按键.png', event);
bins = 1:4;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

% Figure 6
GERP_t = get_plot_erp(event, output_path_root, threshold, {'nb1 = (b1+b7)/2 label 低金额正确'; ...
                            'nb2 = (b2+b8)/2 label 中金额正确'; ...
                            'nb3 = (b3+b9)/2 label 高金额正确'; ...
                            'nb4 = (b4+b10)/2 label 低金额错误'; ...
                            'nb5 = (b5+b11)/2 label 中金额错误'; ...
                            'nb6 = (b6+b12)/2 label 高金额错误'});
figure_name = sprintf('GERP_%s_金额_结果.png', event);
bins = 1:6;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

% Figure 7
GERP_t = get_plot_erp(event, output_path_root, threshold, {'nb1 = (b1+b2+b3+b7+b8+b9)/6 label 正确'; ...
                            'nb2 = (b4+b5+b6+b10+b11+b12)/6 label 错误'});
figure_name = sprintf('GERP_%s_按键.png', event);
bins = 1:2;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

%% Event decision

event = 'decision';
GERP = get_plot_erp(event, output_path_root, threshold, {});

% Figure 8
GERP_t = get_plot_erp(event, output_path_root, threshold, {'nb1 = (b1+b2+b3)/3 label 正确'; ...
                            'nb2 = (b4+b5+b6)/3 label 错误'});
figure_name = sprintf('GERP_%s_按键.png', event);
bins = 1:2;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

% Figure 9
GERP_t = GERP;
figure_name = sprintf('GERP_%s_金额_按键.png', event);
bins = 1:6;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

%% Event response

event = 'response';
GERP = get_plot_erp(event, output_path_root, threshold, {});

% Figure 10
GERP_t = get_plot_erp(event, output_path_root, threshold, {'nb1 = (b1+b2+b3+b4+b5+b6)/6 label 全条件'});
figure_name = sprintf('GERP_%s.png', event);
bins = 1;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

% Figure 11
GERP_t = get_plot_erp(event, output_path_root, threshold, {'nb1 = (b1+b2+b3)/3 label 正确'; ...
                            'nb2 = (b4+b5+b6)/3 label 错误'});
figure_name = sprintf('GERP_%s_按键.png', event);
bins = 1:2;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

% Figure 12
GERP_t = get_plot_erp(event, output_path_root, threshold, {'nb1 = (b1+b4)/2 label 低金额'; ...
                            'nb2 = (b2+b5)/2 label 中金额'; ...
                            'nb3 = (b3+b6)/2 label 高金额'});
figure_name = sprintf('GERP_%s_金额.png', event);
bins = 1:3;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

% Figure 13
GERP_t = GERP;
figure_name = sprintf('GERP_%s_金额_按键.png', event);
bins = 1:6;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

%% Event feedback

event = 'feedback';
GERP = get_plot_erp(event, output_path_root, threshold, {});

% Figure 14
GERP_t = get_plot_erp(event, output_path_root, threshold, {'nb1 = (b1+b2+b3)/3 label 收益'; ...
                            'nb2 = (b4+b5+b6)/3 label 损失'});
figure_name = sprintf('GERP_%s_反馈.png', event);
bins = 1:2;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

% Figure 15
GERP_t = GERP;
figure_name = sprintf('GERP_%s_金额_反馈.png', event);
bins = 1:6;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

%% Event ending

event = 'ending';
GERP = get_plot_erp(event, output_path_root, threshold, {});

% Figure 16
GERP_t = get_plot_erp(event, output_path_root, threshold, {'nb1 = (b1+b2+b3+b4+b5+b6)/6 label 全条件'});
figure_name = sprintf('GERP_%s.png', event);
bins = 1;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

% Figure 17
GERP_t = get_plot_erp(event, output_path_root, threshold, {'nb1 = (b1+b2+b3)/3 label 收益'; ...
                            'nb2 = (b4+b5+b6)/3 label 损失'});
figure_name = sprintf('GERP_%s_反馈.png', event);
bins = 1:2;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

% Figure 18
GERP_t = GERP;
figure_name = sprintf('GERP_%s_金额_反馈.png', event);
bins = 1:6;
plot_GERP_figure(GERP_t, event, channels, bins, toi, figure_name);

%% Help functions
function plot_GERP_figure(GERP, event, channels, bin_list, toi, figure_name)
    % Find corresponding channel indices based on ERP.chanlocs
    result_path_root = './result/';
    chan_indices = nan(1, numel(channels));
    for ch = 1:numel(channels)
        chan_name = channels{ch};
        idx = find(strcmpi({GERP.chanlocs.labels}, chan_name));
        chan_indices(ch) = idx;
    end

    n_chan = numel(chan_indices);
    box_size = [ceil(n_chan/3), 3];
    pop_ploterps(GERP, bin_list, chan_indices, ...
            'Axsize', [0.05 0.08], 'BinNum', 'off', ...
            'Blc', [num2str(min(toi)) ' 0'], 'Box', box_size, ...
            'ChLabel', 'on', 'SEM', 'on', ...
            'FontSizeChan',  10, 'FontSizeLeg',  12, 'FontSizeTicks',  10, ...
            'LegPos', 'bottom', 'LineWidth', 2, ...
            'Maximize', 'on', 'Style', 'Classic', ...
            'Tag', sprintf('ERP_figure_%s', event), 'Transparency', 0.8, ...
            'xscale', [toi(1) toi(2) toi(1):100:toi(2)]);

    title(sprintf('Grand Average ERP for %s', event), 'FontSize', 14);
    saveas(gcf, fullfile(result_path_root, figure_name));
    close(gcf);
end

function GERP = get_plot_erp(event, output_path_root, threshold, bin_formula)
    if isempty(bin_formula)
        grand_erp_filename = sprintf([output_path_root, 'GERP_%s.erp'], event);
        GERP = pop_loaderp('filename', grand_erp_filename);
        return;
    end

    erp_file_list_name = sprintf([output_path_root, '%s_erp_list_%2d.txt'], event, threshold*100);
    subject_erp_paths = readlines(erp_file_list_name);
    subject_erp_paths = subject_erp_paths(subject_erp_paths ~= "");

    temp_dir = fullfile(output_path_root, '.temp_plot_gerp', event, char(java.util.UUID.randomUUID));
    mkdir(temp_dir);
    temp_list_path = fullfile(temp_dir, sprintf('%s_comp_erp_list.txt', event));
    fid = fopen(temp_list_path, 'w');

    for i = 1:numel(subject_erp_paths)
        ERP = pop_loaderp('filename', char(subject_erp_paths(i)));
        ERP_c = pop_binoperator(ERP, bin_formula);
        temp_name = sprintf('sub_%03d_comp.erp', i);
        pop_savemyerp(ERP_c, 'filename', temp_name, 'filepath', temp_dir);
        fprintf(fid, '%s\n', fullfile(temp_dir, temp_name));
    end
    fclose(fid);

    GERP = pop_gaverager(temp_list_path, 'SEM', 'on', 'Weighted', 'on');
    GERP.erpname = ['GERP_' event '_plot_comp'];
end
