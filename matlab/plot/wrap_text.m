function s = wrap_text(str, width)
% WRAP_TEXT  Break STR into lines of at most WIDTH characters at spaces.
w = strsplit(str, ' '); lines = {}; cur = '';
for i = 1:numel(w)
    if isempty(cur), cand = w{i}; else, cand = [cur ' ' w{i}]; end
    if numel(cand) > width && ~isempty(cur), lines{end + 1} = cur; cur = w{i}; else, cur = cand; end %#ok<AGROW>
end
if ~isempty(cur), lines{end + 1} = cur; end
s = strjoin(lines, sprintf('\n'));
end
