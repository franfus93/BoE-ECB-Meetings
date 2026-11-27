function v = month_mean(k, x, ym)
% MONTH_MEAN  Average of a daily series (dates K, values X) within each month YM.
km = dn2ym(k); v = nan(numel(ym), 1);
for i = 1:numel(ym), s = km == ym(i); if any(s), v(i) = mean(x(s)); end, end
end
