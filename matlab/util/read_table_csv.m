function T = read_table_csv(file)
% READ_TABLE_CSV  Read a CSV table with a header line.
%   If the first column is 'date' (yyyy-mm-dd) or 'month' (yyyy-mm) it is kept
%   as text in T.key and decoded into T.dn (datenum) or T.ym (100*year+month);
%   all other columns are numeric (empty = NaN). T.names holds the column names
%   of T.data. Use tcol(T, name) to extract a column.
if ~exist(file, 'file'), error('mpf:missing', 'input file not found: %s', file); end
fid = fopen(file, 'r'); hdr = fgetl(fid); hdr = strrep(hdr, char([239 187 191]), '');
names = strsplit(strtrim(hdr), ','); nc = numel(names);
keyed = any(strcmp(names{1}, {'date', 'month'}));
if keyed, fmt = ['%s' repmat('%f', 1, nc - 1)]; else, fmt = repmat('%f', 1, nc); end
C = textscan(fid, fmt, 'Delimiter', ',', 'EmptyValue', NaN, 'CollectOutput', true);
fclose(fid);
T = struct('keyname', '', 'key', {{}}, 'names', {{}}, 'data', []);
if keyed
    T.keyname = names{1}; T.key = C{1}; T.names = names(2:end); T.data = C{2};
    K = char(T.key); y = (K(:, 1:4) - '0') * [1000; 100; 10; 1]; m = (K(:, 6:7) - '0') * [10; 1];
    if strcmp(T.keyname, 'date'), d = (K(:, 9:10) - '0') * [10; 1]; T.dn = datenum(y, m, d); else, T.ym = 100 * y + m; end
else
    T.names = names; T.data = C{1};
end
if size(T.data, 2) < numel(T.names), T.data(:, end + 1:numel(T.names)) = NaN; end
end
