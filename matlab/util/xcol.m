function x = xcol(hdr, raw, name)
% XCOL  Numeric column NAME of a worksheet read by READ_XLSX_SHEET (non-numbers = NaN).
j = find(strcmp(hdr, name), 1);
if isempty(j), x = nan(size(raw, 1), 1); return; end
x = nan(size(raw, 1), 1);
for i = 1:size(raw, 1)
    v = raw{i, j};
    if (isnumeric(v) || islogical(v)) && isscalar(v), x(i) = double(v); end
end
end
