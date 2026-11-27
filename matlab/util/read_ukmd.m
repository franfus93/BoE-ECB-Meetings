function U = read_ukmd(file)
% READ_UKMD  UK-MD monthly dataset (raw_uk_md.csv): U.names, U.dn (month dates)
% and U.get(name) returning the numeric column ('NA' and blanks = NaN). The
% transformation-code row below the header is skipped.
fid = fopen(file, 'r'); hdr = fgetl(fid); hdr = strrep(hdr, char([239 187 191]), '');
names = strsplit(hdr, ','); nc = numel(names);
C = textscan(fid, repmat('%s', 1, nc), 'Delimiter', ',', 'ReturnOnError', false); fclose(fid);
C = [C{:}]; C = C(2:end, :);                                      % drop the 'Transform' row
jd = find(strcmp(names, 'Date'), 1); D = C(:, jd); dn = zeros(numel(D), 1);
for i = 1:numel(D), v = sscanf(D{i}, '%d/%d/%d'); dn(i) = datenum(v(3), v(1), v(2)); end
U.names = names; U.dn = dn; U.ym = dn2ym(dn); U.C = C;
U.get = @(nm) str2double(C(:, find(strcmp(names, nm), 1)));
end
