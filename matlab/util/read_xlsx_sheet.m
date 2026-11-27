function [hdr, raw] = read_xlsx_sheet(file, sheet)
% READ_XLSX_SHEET  Header row and data rows of a worksheet of an .xlsx file,
% read directly from the workbook XML (base MATLAB / Octave, no toolbox and no
% spreadsheet package). Numbers (including dates, returned as Excel serial
% numbers) come back as doubles, text as char, booleans as 0/1, empty cells as NaN.
%
% The XML is scanned with plain text searches (strfind), not regular
% expressions with capture groups, whose treatment differs between MATLAB and Octave.
if ~exist(file, 'file'), error('mpf:missing', 'workbook not found: %s', file); end
tmp = tempname; mkdir(tmp); cleanup = onCleanup(@() rmdir(tmp, 's')); %#ok<NASGU>
unzip(file, tmp);
wb = fileread(fullfile(tmp, 'xl', 'workbook.xml'));
rels = fileread(fullfile(tmp, 'xl', '_rels', 'workbook.xml.rels'));

% ---- sheet name -> relationship id -> file ----
sh = tags(wb, '<sheet '); rid = '';
for i = 1:numel(sh)
    if strcmp(xml_unescape(attr(sh{i}, 'name')), sheet), rid = attr(sh{i}, 'r:id'); break; end
end
if isempty(rid), error('mpf:sheet', 'sheet %s not found in %s', sheet, file); end
rl = tags(rels, '<Relationship '); target = '';
for i = 1:numel(rl), if strcmp(attr(rl{i}, 'Id'), rid), target = attr(rl{i}, 'Target'); break; end, end
if isempty(target), error('mpf:sheet', 'no file for sheet %s in %s', sheet, file); end
if strncmp(target, '/', 1), target = target(2:end); end
if strncmp(target, 'xl/', 3), target = target(4:end); end

% ---- shared strings ----
ss = {}; fss = fullfile(tmp, 'xl', 'sharedStrings.xml');
if exist(fss, 'file')
    t = fileread(fss); a = sort([strfind(t, '<si>'), strfind(t, '<si/>'), strfind(t, '<si ')]); ss = cell(numel(a), 1);
    b = [a(2:end) - 1, numel(t)];
    for i = 1:numel(a), ss{i} = xml_unescape(text_runs(t(a(i):b(i)))); end
end

% ---- cells ----
x = fileread(fullfile(tmp, 'xl', strrep(target, '/', filesep)));
p = strfind(x, '<c '); n = numel(p);
if n == 0, error('mpf:empty', 'no cells read from sheet %s of %s', sheet, file); end
pe = [p(2:end) - 1, numel(x)]; R = zeros(n, 1); C = R; V = cell(n, 1);
for i = 1:n
    ch = x(p(i):pe(i)); q = find(ch == '>', 1); a = ch(4:q - 1);          % a: the attributes of the <c ...> tag
    ref = attr(a, 'r'); typ = attr(a, 't'); L = ref(isletter(ref));
    C(i) = sum((double(L) - 64) .* 26 .^ (numel(L) - 1:-1:0)); R(i) = str2double(ref(~isletter(ref)));
    body = '';
    if isempty(a) || a(end) ~= '/'                                         % not a self-closed (empty) cell
        e = strfind(ch, '</c>'); if ~isempty(e), body = ch(q + 1:e(1) - 1); end
    end
    [v, found] = between(body, '<v>', '</v>');
    if strcmp(typ, 'inlineStr')
        V{i} = xml_unescape(text_runs(body));
    elseif ~found
        V{i} = NaN;
    elseif strcmp(typ, 's')
        V{i} = ss{str2double(v) + 1};
    elseif any(strcmp(typ, {'str', 'e'}))
        V{i} = xml_unescape(v);
    else
        V{i} = str2double(v);                           % numbers, dates (serials) and booleans
    end
end
raw = num2cell(nan(max(R), max(C))); for i = 1:n, raw{R(i), C(i)} = V{i}; end
hdr = raw(1, :); raw = raw(2:end, :);
for j = 1:numel(hdr)
    if isnumeric(hdr{j}), if isnan(hdr{j}), hdr{j} = ''; else, hdr{j} = num2str(hdr{j}); end, end
end
end

function T = tags(s, open)
% the opening tags that start with OPEN (e.g. '<sheet '), each up to its '>'
p = strfind(s, open); T = cell(numel(p), 1);
for i = 1:numel(p), q = find(s(p(i):end) == '>', 1); T{i} = s(p(i):p(i) + q - 1); end
end

function v = attr(s, name)
% value of attribute NAME in the text of a tag ('' if absent)
v = ''; s = [' ' s]; key = [' ' name '="']; k = strfind(s, key);
if isempty(k), return; end
rest = s(k(1) + numel(key):end); e = find(rest == '"', 1);
if ~isempty(e), v = rest(1:e - 1); end
end

function [v, found] = between(s, a, b)
% text between the first A and the following B
v = ''; found = false; i = strfind(s, a); if isempty(i), return; end
st = i(1) + numel(a); j = strfind(s(st:end), b); if isempty(j), return; end
v = s(st:st + j(1) - 2); found = true;
end

function s = text_runs(x)
% concatenated contents of the <t>...</t> elements (<t> or <t attributes>)
s = ''; p = sort([strfind(x, '<t>'), strfind(x, '<t ')]);
for i = 1:numel(p)
    q = find(x(p(i):end) == '>', 1); st = p(i) + q; e = strfind(x(st:end), '</t>');
    if ~isempty(e), s = [s x(st:st + e(1) - 2)]; end %#ok<AGROW>
end
end

function s = xml_unescape(s)
s = strrep(s, '&lt;', '<'); s = strrep(s, '&gt;', '>'); s = strrep(s, '&quot;', '"'); s = strrep(s, '&apos;', ''''); s = strrep(s, '&amp;', '&');
end
