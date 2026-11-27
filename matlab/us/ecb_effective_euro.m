function [dn, v] = ecb_effective_euro(P)
% ECB_EFFECTIVE_EURO  Daily trade-weighted euro (log, foreign currency per euro)
% from ECB reference rates: weights USD .30, GBP .25, JPY .10, CHF .12, SEK .07, CZK .06, PLN .10.
file = fullfile(P.raw, 'dl_fx', 'ecb', 'eurofxref-hist.csv'); fid = fopen(file, 'r'); hdr = strsplit(strtrim(fgetl(fid)), ',');
C = textscan(fid, repmat('%s', 1, numel(hdr)), 'Delimiter', ','); fclose(fid); C = [C{:}];
cur = {'USD', 'GBP', 'JPY', 'CHF', 'SEK', 'CZK', 'PLN'}; w = [.30 .25 .10 .12 .07 .06 .10]; L = zeros(size(C, 1), 7);
for j = 1:7, L(:, j) = log(str2double(C(:, strcmp(hdr, cur{j})))); end
ok = all(isfinite(L), 2); D = char(C(ok, 1)); dn = datenum(str2double(cellstr(D(:, 1:4))), str2double(cellstr(D(:, 6:7))), str2double(cellstr(D(:, 9:10))));
v = L(ok, :) * w'; [dn, o] = sort(dn); v = v(o);
end
