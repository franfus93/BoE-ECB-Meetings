function ym = ym_range(y0, m0, y1, m1)
% YM_RANGE  Months from (y0, m0) to (y1, m1) as 100*year+month, column vector.
k0 = 12 * y0 + m0 - 1; k1 = 12 * y1 + m1 - 1; k = (k0:k1)';
ym = 100 * floor(k / 12) + mod(k, 12) + 1;
end
