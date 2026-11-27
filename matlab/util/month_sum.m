function s = month_sum(dn, v, ym)
% MONTH_SUM  Sum of event values V (dates DN, datenum) within each month of YM
% (100*year+month); non-finite values are skipped, months without events are 0.
[y, m] = datevec_ym(dn); k = 100 * y + m; ok = isfinite(v);
s = zeros(numel(ym), 1); [tf, loc] = ismember(k(ok), ym); vv = v(ok);
s = s + accumarray(loc(tf), vv(tf), [numel(ym), 1]);
end
function [y, m] = datevec_ym(dn)
V = datevec(dn); y = V(:, 1); m = V(:, 2);
end
