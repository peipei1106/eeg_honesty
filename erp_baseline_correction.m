function EEG = erp_baseline_correction(EEG, baseline_data)
    % baseline_data: trials x channels matrix, averaged over time points in baseline window
    % EEG: EEGLAB structure containing EEG data (channels x time points x trials)
    % output: baseline-corrected EEG 
    raw_erp = EEG.data; % channels x time points x trials
    bcl_erp = raw_erp; % initialize baseline-corrected ERP
    n_trials = size(raw_erp, 3);
    n_timepoints = size(raw_erp, 2);
    for t = 1:n_trials
        % baseline_data(t,:) is 1 x channels
        % Replicate across time dimension: channels x time_points
        baseline_matrix = repmat(baseline_data(t,:)', 1, n_timepoints);
        bcl_erp(:,:,t) = raw_erp(:,:,t) - baseline_matrix;
    end
    EEG.data = bcl_erp;
    return;
end