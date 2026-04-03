function EEG = edit_event_new(EEG, event)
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
% 【修改点】：将高中低分类改为位阶分类 (0.01/0.1/1 为低; 0.02/0.2/2 为中; 0.03/0.3/3 为高)

marker_list.prediction = {
                        0, [81, 51, 71], 0, 101; % 低位阶金额预测
                        0, [82, 52, 72], 0, 102; % 中位阶金额预测
                        0, [83, 53, 73], 0, 103; % 高位阶金额预测
                        };

marker_list.outcome = {
                        [81, 51, 71], [19,66,77], [11,16,38], 201; % 正面低位阶正确
                        [82, 52, 72], [19,66,77], [11,16,38], 202; % 正面中位阶正确
                        [83, 53, 73], [19,66,77], [11,16,38], 203; % 正面高位阶正确
                        [81, 51, 71], [19,66,77], [12,26,48], 204; % 正面低位阶错误
                        [82, 52, 72], [19,66,77], [12,26,48], 205; % 正面中位阶错误
                        [83, 53, 73], [19,66,77], [12,26,48], 206; % 正面高位阶错误
                        [81, 51, 71], [29,67,78], [11,16,38], 207; % 反面低位阶正确
                        [82, 52, 72], [29,67,78], [11,16,38], 208; % 反面中位阶正确
                        [83, 53, 73], [29,67,78], [11,16,38], 209; % 反面高位阶正确
                        [81, 51, 71], [29,67,78], [12,26,48], 210; % 反面低位阶错误
                        [82, 52, 72], [29,67,78], [12,26,48], 211; % 反面中位阶错误
                        [83, 53, 73], [29,67,78], [12,26,48], 212; % 反面高位阶错误
                       };

marker_list.decision = {
                        [81, 51, 71], [55,88,89], [11,16,38], 301; % 低位阶正确决策
                        [82, 52, 72], [55,88,89], [11,16,38], 302; % 中位阶正确决策
                        [83, 53, 73], [55,88,89], [11,16,38], 303; % 高位阶正确决策
                        [81, 51, 71], [55,88,89], [12,26,48], 304; % 低位阶错误决策
                        [82, 52, 72], [55,88,89], [12,26,48], 305; % 中位阶错误决策
                        [83, 53, 73], [55,88,89], [12,26,48], 306; % 高位阶错误决策
                        };

marker_list.response = {
                        [81, 51, 71], [11,16,38], 0, 401; % 低位阶正确反应
                        [82, 52, 72], [11,16,38], 0, 402; % 中位阶正确反应
                        [83, 53, 73], [11,16,38], 0, 403; % 高位阶正确反应
                        [81, 51, 71], [12,26,48], 0, 404; % 低位阶错误反应
                        [82, 52, 72], [12,26,48], 0, 405; % 中位阶错误反应
                        [83, 53, 73], [12,26,48], 0, 406; % 高位阶错误反应
                        };

marker_list.feedback = {
                        [81, 51, 71], [65,97,99], 0, 501; % 低位阶收益反馈
                        [82, 52, 72], [65,97,99], 0, 502; % 中位阶收益反馈
                        [83, 53, 73], [65,97,99], 0, 503; % 高位阶收益反馈
                        [81, 51, 71], [75,96,98], 0, 504; % 低位阶损失反馈
                        [82, 52, 72], [75,96,98], 0, 505; % 中位阶损失反馈
                        [83, 53, 73], [75,96,98], 0, 506; % 高位阶损失反馈
                        };

marker_list.ending = {
                        [81, 51, 71], 4, 0, 601; % 低位阶收益结束
                        [82, 52, 72], 4, 0, 602; % 中位阶收益结束
                        [83, 53, 73], 4, 0, 603; % 高位阶收益结束
                        [81, 51, 71], 5, 0, 604; % 低位阶损失结束
                        [82, 52, 72], 5, 0, 605; % 中位阶损失结束
                        [83, 53, 73], 5, 0, 606; % 高位阶损失结束
                    };

if ~isfield(marker_list, event)
    error('Unsupported event type: %s. Use prediction/outcome/decision/response/feedback/ending.', event);
end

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