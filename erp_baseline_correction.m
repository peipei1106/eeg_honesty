function erp_baseline_correction(ERP, baseline_data)
    % baseline_data: trial x channel matrix, averaged over time points in baseline window
    % ERP: ERPLAB structure containing ERP data (channels x time points x trials)
    % output: baseline-corrected ERP (channels x trials)
    raw_erp = ERP.bindata; % channels x time points x trials
    bcl_erp = raw_erp; % initialize baseline-corrected ERP
    n_trials = size(raw_erp, 3);
    for t = 1:n_trials
        bcl_erp(:,:,t) = raw_erp(:,:,t) - baseline_data(t,:)';
    end
    ERP.bindata = bcl_erp;
end