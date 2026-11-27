function r = corr1(a, b)
% CORR1  Pearson correlation of two vectors (base MATLAB).
a = a(:) - mean(a(:)); b = b(:) - mean(b(:)); r = (a' * b) / sqrt((a' * a) * (b' * b));
end
