%% Get ERP values for statistical analysis
latency = [280 320];
polarity = 'positive';
% This parameter need to be modified according to the actual number of bins of the event type
bin_indices = 1:numel(GERP.bindescr);
pop_geterpvalues(erp_file_list_name, latency, bin_indices, chan_indices, ...
            'Baseline', [num2str(min(toi)) ' 0'], 'FileFormat', 'erpset', 'Fracreplace', 'NaN', ...
            'Peakpolarity', polarity, 'Measure', 'peakampbl', 'Warning', 'on', ...
            'Binlabel', 'on', 'SendtoWorkspace', 'on');

% TO-DO
% There seemly be a MEASUREMENT variable after running pop_geterpvalues
% Extract all subjects' ERP peak values for each event type
% Run RM-ANOVA on these values