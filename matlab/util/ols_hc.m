function [b, se, e, V] = ols_hc(y, X)
% OLS_HC  OLS with HC1 robust standard errors.
b = X \ y; e = y - X * b; n = numel(y); XtXi = inv(X' * X);
V = XtXi * (X' * (X .* (e .^ 2))) * XtXi * n / (n - size(X, 2)); se = sqrt(diag(V));
end
