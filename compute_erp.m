function ERP=compute_erp(EEG, sub)
erpname = sprintf('sub%03dERP', sub);
ERP = pop_averager(EEG, 'Criterion', 'good', 'DQ_custom_wins', 0, 'DQ_flag', 1, ...
    'DQ_preavg_txt', 0, 'ExcludeBoundary', 'on', 'SEM', 'on' );
%     ERP = pop_binoperator( ERP, {  'b9 = b1 + b5 label rich share'});
%     ERP = pop_binoperator( ERP, {  'b10 = b2 + b6 label scarce share'});
%     ERP = pop_binoperator( ERP, {  'b11 = b3 + b7 label rich betray'});
%     ERP = pop_binoperator( ERP, {  'b12 = b4 + b8 label scarce betray'});
ERP.erpname = erpname;
%     ERP = pop_savemyerp(ERP, 'filename', strcat(erpname, '.erp'), 'filepath', sprintf('./%s/erp',type));