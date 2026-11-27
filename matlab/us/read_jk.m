function J = read_jk(P)
% READ_JK  Jarocinski-Karadi (2020) replication file (data/data.csv), monthly.
%   J.ym (100*year+month), J.get(name) numeric column ('.' and blanks = NaN).
fid = fopen(fullfile(P.data, 'data.csv'), 'r'); hdr = strsplit(strtrim(fgetl(fid)), ','); nc = numel(hdr);
C = textscan(fid, repmat('%s', 1, nc), 'Delimiter', ','); fclose(fid); C = [C{:}];
J.names = hdr; J.ym = 100 * str2double(C(:, 1)) + str2double(C(:, 2));
J.get = @(nm) str2double(C(:, find(strcmp(hdr, nm), 1)));
end
