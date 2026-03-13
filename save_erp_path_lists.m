function erp_list_filename = save_erp_path_lists(output_path_root, event_types)
%SAVE_ERP_PATH_LISTS Scan subject folders for ERP files and save per-event lists.
%
%   erp_file_paths = save_erp_path_lists(output_path_root, event_types)
%   searches all first-level subject folders under output_path_root, finds
%   ERP files named as <subject_id>_<event_type>.erp, and writes one txt
%   list per event type to output_path_root.

if nargin < 2 || isempty(event_types)
    error('event_types must be provided and cannot be empty.');
end

% Initialize output structure.
erp_file_paths = struct();
for e = 1:length(event_types)
    erp_file_paths.(event_types{e}) = {};
end

% Get subject directories under output root.
d = dir(output_path_root);
is_subdir = [d.isdir] & ~ismember({d.name}, {'.', '..'});
subject_dirs = d(is_subdir);

% Sort subject folders by name to keep output deterministic.
[~, idx] = sort({subject_dirs.name});
subject_dirs = subject_dirs(idx);

for s = 1:length(subject_dirs)
    sub_id = subject_dirs(s).name;
    sub_path = fullfile(output_path_root, sub_id);

    for e = 1:length(event_types)
        event_type = event_types{e};
        erp_filename = [sub_id '_' event_type '.erp'];
        erp_full_path = fullfile(sub_path, erp_filename);

        if isfile(erp_full_path)
            erp_file_paths.(event_type){end+1} = erp_full_path;
        end
    end
end

% Save one txt list per event type.
for e = 1:length(event_types)
    event_type = event_types{e};
    erp_list_filename = fullfile(output_path_root, [event_type '_erp_list.txt']);

    fid = fopen(erp_list_filename, 'w');
    if fid == -1
        error('Cannot open file %s for writing', erp_list_filename);
    end

    for i = 1:length(erp_file_paths.(event_type))
        fprintf(fid, '%s\n', erp_file_paths.(event_type){i});
    end

    fclose(fid);
    fprintf('ERP file paths for %s saved to: %s\n', event_type, erp_list_filename);
end
end
