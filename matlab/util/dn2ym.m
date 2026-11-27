function ym = dn2ym(dn)
% DN2YM  datenum to 100*year+month.
V = datevec(dn); ym = 100 * V(:, 1) + V(:, 2);
end
