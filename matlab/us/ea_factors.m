function [F, info] = ea_factors(P, opt)
% EA_FACTORS  Target, timing, forward-guidance and QE factors of the ECB from the
% window surprises of the EA-MPD, following Altavilla, Brugnolini, Gurkaynak,
% Motto and Ragusa (2019).
%
%   [F, info] = ea_factors(P, opt)
%   P     the paths of MPF_SETUP
%   opt   fields, defaults in brackets:
%         cutoff   decisions before this date fix the QE factor ['2008-08-07']
%         first    first decision used to extract the factors; the factors are
%                  computed for the earlier decisions with the same weights
%                  ['2002-01-01', the start of the sample of the paper]
%
% Seven surprises in each window: the OIS rates at 1, 3 and 6 months, 1 and 2
% years, and the German 5- and 10-year yields (the OIS rates at those maturities
% start in 2011). They are standardised over the decisions with all seven.
%   press release window     the first principal component is the target factor,
%                            scaled to a unit effect on the 1-month OIS
%   press conference window  the first three principal components are rotated so
%                            that only the first (timing) loads on the 1-month
%                            OIS; of the other two, QE is the one with the
%                            smallest variance before the cutoff, forward
%                            guidance the other. Scaled to a unit effect on the
%                            6-month OIS (timing), the 2-year OIS (forward
%                            guidance) and the 10-year yield (QE)
% A positive value is a tightening.
%
%   F      struct: dates (datenum, one per ECB decision of the EA-MPD), target,
%          timing, fg, qe (NaN where a surprise is missing)
%   info   loadings of the surprises on the factors (7-by-1 and 7-by-3), names,
%          share of the variance explained and number of decisions in each window
if nargin < 2 || isempty(opt), opt = struct(); end
opt = set_defaults(opt, struct('cutoff', '2008-08-07', 'first', '2002-01-01')); t0 = datenum(opt.first, 'yyyy-mm-dd');
nm = {'OIS_1M', 'OIS_3M', 'OIS_6M', 'OIS_1Y', 'OIS_2Y', 'DE5Y', 'DE10Y'}; xl = fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx');
Ae = read_mpd_sheet(xl, 'Monetary Event Window', 'date'); ad = Ae.dn(:); n = numel(ad);
F = struct('dates', ad, 'target', nan(n, 1), 'timing', nan(n, 1), 'fg', nan(n, 1), 'qe', nan(n, 1));

% ---- press release window: one factor ----
[X, ok] = surprises(xl, 'Press Release Window', nm, ad);
es = ok & ad >= t0; mu = mean(X(es, :)); sd = std(X(es, :), 1); Ze = (X(es, :) - mu) ./ sd; [~, Sg, V] = svd(Ze, 'econ'); ev = diag(Sg) .^ 2;
sg = std(Ze * V(:, 1), 1); L = V(:, 1) * sg .* sd(:); g = ((X(ok, :) - mu) ./ sd) * V(:, 1) / sg;   % unit-variance component over the estimation sample; loadings in the units of the surprises
s = L(1); F.target(ok) = g * s; info.target_loadings = L / s; info.target_share = ev(1) / sum(ev); info.release_decisions = sum(es);

% ---- press conference window: three factors ----
[X, ok] = surprises(xl, 'Press Conference Window', nm, ad);
es = ok & ad >= t0; mu = mean(X(es, :)); sd = std(X(es, :), 1); Ze = (X(es, :) - mu) ./ sd; [~, Sg, V] = svd(Ze, 'econ'); ev = diag(Sg) .^ 2;
sG = std(Ze * V(:, 1:3), 1); Gs = (Ze * V(:, 1:3)) ./ sG; L = V(:, 1:3) .* sG; Ga = (((X(ok, :) - mu) ./ sd) * V(:, 1:3)) ./ sG;   % Gs: estimation sample; Ga: every decision
u0 = L(1, :)' / norm(L(1, :)); [Uc, ~, ~] = svd(eye(3) - u0 * u0'); W = Uc(:, 1:2);        % the plane that does not load on the 1-month OIS
H = Gs * W; pre = ad(es) < datenum(opt.cutoff, 'yyyy-mm-dd');
[EV, DD] = eig(cov(H(pre, :))); [~, o] = sort(diag(DD)); EV = EV(:, o);
R = [u0, W * EV(:, 2), W * EV(:, 1)];                                                    % timing, forward guidance, QE
Fu = Ga * R; Lf = (L * R) .* sd(:); k = [3 5 7];
for f = 1:3, s = Lf(k(f), f); Fu(:, f) = Fu(:, f) * s; Lf(:, f) = Lf(:, f) / s; end
F.timing(ok) = Fu(:, 1); F.fg(ok) = Fu(:, 2); F.qe(ok) = Fu(:, 3);
info.conference_loadings = Lf; info.conference_share = sum(ev(1:3)) / sum(ev); info.conference_decisions = sum(es); info.names = nm; info.cutoff = opt.cutoff;
end

function [X, ok] = surprises(xl, sheet, nm, ad)
A = read_mpd_sheet(xl, sheet, 'date'); X = nan(numel(ad), numel(nm)); [tf, loc] = ismember(ad, A.dn(:));
for j = 1:numel(nm), v = A.v(nm{j}); v = v(:); X(tf, j) = v(loc(tf)); end
ok = all(isfinite(X), 2) & ad < datenum(2100, 1, 1);
end
