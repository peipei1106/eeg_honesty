function EEG = erp_baseline_correction(EEG, baseline_data)
    % baseline_data: trials x channels matrix
    % EEG: EEGLAB structure containing EEG data (channels x time points x trials)
    % output: baseline-corrected EEG 
    raw_erp = EEG.data; % channels x time points x trials
    baseline_3d = permute(baseline_data, [2, 3, 1]); % channels x 1 x trials
    EEG.data = bsxfun(@minus, raw_erp, baseline_3d);
    return;
end