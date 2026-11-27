function v = lookup_ym(k, x, ym)
% LOOKUP_YM  Values of a monthly series (keys K = 100*year+month) at months YM (NaN if absent).
v = nan(numel(ym), 1); [tf, loc] = ismember(ym, k); v(tf) = x(loc(tf));
end
