function EEG = edit_event(EEG, event)
n_events = length(EEG.event);
event_list = nan(1, n_events);

for i = 1:n_events
    event_type = EEG.event(i).type;
    if ischar(event_type) || isstring(event_type)
        event_type = str2double(event_type);
    end

    if isempty(event_type) || isnan(event_type)
        error('Event type at index %d cannot be converted to numeric.', i);
    end

    EEG.event(i).type = event_type;
    event_list(i) = event_type;
end

if ~ischar(event) && ~isstring(event)
    error('Input "event" must be a character vector or string.');
end
event = char(event);

% 试次流程：预测-结果-决策-反应-反馈-结束
% marker_list.({event})：起始事件；目标事件；结束事件；新事件标记

if strcmp(event, 'prediction')
   return
end

marker_list.prediction = {
                        0, [81:83], 0, 101; % 低金钱预测
                        0, [51:53], 0, 102; % 中金钱预测
                        0, [71:73], 0, 103; % 高金钱预测
                        };

marker_list.outcome = {
                        [81:83], [19,66,77], [11,16,38], 201;               % 正面低金钱正确
                        [51:53], [19,66,77], [11,16,38], 202;               % 正面中金钱正确
                        [71:73], [19,66,77], [11,16,38], 203;               % 正面高金钱正确
                        [81:83], [19,66,77], [12,26,48], 204;               % 正面低金钱错误
                        [51:53], [19,66,77], [12,26,48], 205;               % 正面中金钱错误
                        [71:73], [19,66,77], [12,26,48], 206;               % 正面高金钱错误
                        [81:83], [29,67,78], [11,16,38], 207;               % 反面低金钱正确
                        [51:53], [29,67,78], [11,16,38], 208;               % 反面中金钱正确
                        [71:73], [29,67,78], [11,16,38], 209;               % 反面高金钱正确
                        [81:83], [29,67,78], [12,26,48], 210;               % 反面低金钱错误
                        [51:53], [29,67,78], [12,26,48], 211;               % 反面中金钱错误
                        [71:73], [29,67,78], [12,26,48], 212;               % 反面高金钱错误
                       };

marker_list.decision = {
                        [81:83], [55,88,89], [11,16,38], 301;              % 低金钱正确决策
                        [51:53], [55,88,89], [11,16,38], 302;              % 中金钱正确决策
                        [71:73], [55,88,89], [11,16,38], 303;              % 高金钱正确决策
                        [81:83], [55,88,89], [12,26,48], 304;              % 低金钱错误决策
                        [51:53], [55,88,89], [12,26,48], 305;              % 中金钱错误决策
                        [71:73], [55,88,89], [12,26,48], 306;              % 高金钱错误决策
                        };

marker_list.response = {
                        [81:83], [11,16,38], 0, 401;                         % 低金钱正确反应
                        [51:53], [11,16,38], 0, 402;                         % 中金钱正确反应
                        [71:73], [11,16,38], 0, 403;                         % 高金钱正确反应
                        [81:83], [12,26,48], 0, 404;                         % 低金钱错误反应
                        [51:53], [12,26,48], 0, 405;                         % 中金钱错误反应
                        [71:73], [12,26,48], 0, 406;                         % 高金钱错误反应
                        };

marker_list.feedback = {
                        [81:83], [65,97,99], 0, 501;                         % 低金钱收益反馈
                        [51:53], [65,97,99], 0, 502;                         % 中金钱收益反馈
                        [71:73], [65,97,99], 0, 503;                         % 高金钱收益反馈
                        [81:83], [75,96,98], 0, 504;                         % 低金钱损失反馈
                        [51:53], [75,96,98], 0, 505;                         % 中金钱损失反馈
                        [71:73], [75,96,98], 0, 506;                         % 高金钱损失反馈
                        };

marker_list.ending = {
                    [81:83], 4, 0, 601;                     % 低金钱收益结束
                    [51:53], 4, 0, 602;                     % 中金钱收益结束
                    [71:73], 4, 0, 603;                     % 高金钱收益结束
                    [81:83], 5, 0, 604;                     % 低金钱损失结束
                    [51:53], 5, 0, 605;                     % 中金钱损失结束
                    [71:73], 5, 0, 606;                     % 高金钱损失结束
                    };

if ~isfield(marker_list, event)
    error('Unsupported event type: %s. Use prediction/outcome/decision/response/feedback/ending.', event);
end

% 在EEG.event中找到符合条件的目标事件，并修改其type为新事件标记
% 匹配规则为marker_list.({event})中的四列：起始事件；目标事件；结束事件；新事件标记
% 匹配规则：先匹配起始事件，再匹配目标事件，最后匹配结束事件
% 起始事件、目标事件、结束事件之间最多各自间隔5个事件标记
% 如起始事件或结束事件为0，则表示不进行该步骤的匹配

rules = marker_list.(event);
max_gap = 5;
if strcmp(event, 'ending')
    max_gap = 6;
end
replaced_idx = false(1, n_events);

for i = 1:n_events
    if replaced_idx(i)
        continue;
    end

    for j = 1:size(rules, 1)
        start_codes = rules{j, 1};
        target_codes = rules{j, 2};
        end_codes = rules{j, 3};
        new_code = rules{j, 4};

        if ~ismember(event_list(i), target_codes)
            continue;
        end

        start_ok = true;
        if ~isequal(start_codes, 0)
            left_idx = max(1, i - max_gap);
            start_ok = any(ismember(event_list(left_idx:i-1), start_codes));
        end

        if ~start_ok
            continue;
        end

        end_ok = true;
        if ~isequal(end_codes, 0)
            right_idx = min(n_events, i + max_gap);
            end_ok = any(ismember(event_list(i+1:right_idx), end_codes));
        end

        if end_ok
            EEG.event(i).type = new_code;
            event_list(i) = new_code;
            replaced_idx(i) = true;
            break;
        end
    end
end

EEG = eeg_checkset(EEG, 'eventconsistency');
end
