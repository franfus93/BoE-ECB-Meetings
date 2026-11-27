function [k, v] = tseries(T, name)
% TSERIES  Non-missing observations of column NAME: keys (datenum or ym) and values.
x = tcol(T, name); ok = isfinite(x);
if isfield(T, 'dn'), k = T.dn(ok); else, k = T.ym(ok); end
v = x(ok);
end
