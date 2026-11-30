function [F, info] = uk_factors(E, use, opt)
% UK_FACTORS  Target, path and QE factors re-extracted from the window surprises
% of the UK-MPD over a chosen set of events, as in Braun, Miranda-Agrippino and
% Saha (2025, section 2.2.2), who follow Swanson (2021).
%
%   [F, info] = uk_factors(E, use, opt)
%   E     the UK-MPD as read by UK_MPD
%   use   logical, one entry per event: the events used to extract the factors
%         (announcements and press conferences pooled, as in the paper)
%   opt   fields, defaults in brackets:
%         cutoff   events before this date fix the QE factor ['2008-09-01']
%         futures  'spliced': the four short-sterling futures, replaced by the
%                  four SONIA futures where the former are missing (after the
%                  end of Libor); 'libor': short-sterling futures only ['spliced']
%         surprises  an n-by-7 matrix that replaces the window surprises of the
%                  UK-MPD, one row per event and the columns in the order below,
%                  e.g. the daily changes of UK_DAILY_SURPRISES [[] = the UK-MPD]
%
% Method. The seven surprises (four quarterly rate futures, 2-, 5- and 10-year
% gilt yields) are standardised over the events used, and their first three
% principal components are taken. The components are rotated so that only the
% first factor (target) loads on the front future; of the two factors left, QE is
% the one with the smallest variance over the events before the cutoff, path the
% other. Each factor is scaled as in the paper's appendix: unit loading on the
% front future (target), on the fourth future (path) and on the 10-year yield
% (QE), so that a positive value is a tightening.
%
%   F      numel(use)-by-3 [target, path, QE], NaN outside the events used or
%          where a surprise is missing
%   info   loadings (7-by-3), the names of the surprises, the share of the
%          variance of the standardised surprises the three factors explain, and
%          the number of events used
if nargin < 3 || isempty(opt), opt = struct(); end
opt = set_defaults(opt, struct('cutoff', '2008-09-01', 'futures', 'spliced', 'surprises', []));
nm = {'FSScm1', 'FSScm2', 'FSScm3', 'FSScm4', 'GB2YT=RR', 'GB5YT=RR', 'GB10YT=RR'};
n = numel(E.dd); A = zeros(n, 7);
for j = 1:7, A(:, j) = E.col(nm{j}); end
if ~isempty(opt.surprises)
    if ~isequal(size(opt.surprises), [n 7]), error('uk_factors:surprises', 'surprises must have one row per event and seven columns'); end
    A = opt.surprises;
elseif strcmp(opt.futures, 'spliced')
    for j = 1:4
        s = E.col(sprintf('SON3c%d', j)); fill_ = ~isfinite(A(:, j)) & isfinite(s); A(fill_, j) = s(fill_);
    end
elseif ~strcmp(opt.futures, 'libor')
    error('uk_factors:futures', 'futures must be ''spliced'' or ''libor''');
end
use = use(:) & all(isfinite(A), 2) & E.dd(:) < datenum(2100, 1, 1);
if sum(use) < 30, error('uk_factors:events', 'only %d events with all seven surprises', sum(use)); end
X = A(use, :); mu = mean(X); sd = std(X, 1); Z = (X - mu) ./ sd;
[~, S, V] = svd(Z, 'econ'); ev = diag(S) .^ 2; G = Z * V(:, 1:3);                 % principal components
sG = std(G, 1); Gs = G ./ sG; L = V(:, 1:3) .* sG;                                   % unit-variance components; loadings of Z on them
u0 = L(1, :)' / norm(L(1, :));                                                       % direction of the front future
[Uc, ~, ~] = svd(eye(3) - u0 * u0'); W = Uc(:, 1:2);                                  % the plane that does not load on it
H = Gs * W; pre = E.dd(use) < datenum(opt.cutoff, 'yyyy-mm-dd');
[EV, DD] = eig(cov(H(pre, :))); [~, o] = sort(diag(DD)); EV = EV(:, o);
R = [u0, W * EV(:, 2), W * EV(:, 1)];                                                % target, path, QE
Fu = Gs * R; Lf = (L * R) .* sd(:);                                                  % factors and loadings of the surprises in their own units
k = [1 4 7]; for f = 1:3, s = Lf(k(f), f); Fu(:, f) = Fu(:, f) * s; Lf(:, f) = Lf(:, f) / s; end
F = nan(n, 3); F(use, :) = Fu;
info = struct('loadings', Lf, 'names', {nm}, 'share', sum(ev(1:3)) / sum(ev), 'events', sum(use), 'cutoff', opt.cutoff);
end
