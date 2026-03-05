function ERP=compute_erp(EEG, sub_id, event_type)
erpname = sprintf('ERP_%s', event_type);
output_path = sprintf('./output/%s/', sub_id);
ERP = pop_averager(EEG, 'Criterion', 'good', 'DQ_custom_wins', 0, 'DQ_flag', 1, ...
    'DQ_preavg_txt', 0, 'ExcludeBoundary', 'on', 'SEM', 'on' );

ERP.erpname = erpname;
ERP = pop_savemyerp(ERP, 'filename', strcat(erpname, '.erp'), 'filepath', output_path);