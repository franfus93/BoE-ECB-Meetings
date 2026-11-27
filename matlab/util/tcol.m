function [x, ok] = tcol(T, name)
% TCOL  Column NAME of a table read by READ_TABLE_CSV (rows with NaN kept).
j = find(strcmp(T.names, name), 1);
if isempty(j), error('mpf:column', 'column %s not found', name); end
x = T.data(:, j); ok = isfinite(x);
end
