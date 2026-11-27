function c = daily_change(k, x, dates, maxgap, scale)
% DAILY_CHANGE  One-day change SCALE*(x(t) - x(t-1)) of a daily series (keys K,
% values X) on each of DATES; NaN if the date is missing or the previous
% observation is more than MAXGAP calendar days earlier (Inf = no check).
[k, o] = sort(k); x = x(o); c = nan(numel(dates), 1); [tf, j] = ismember(dates, k);
for i = find(tf(:))'
    if j(i) >= 2 && k(j(i)) - k(j(i) - 1) <= maxgap, c(i) = scale * (x(j(i)) - x(j(i) - 1)); end
end
end
