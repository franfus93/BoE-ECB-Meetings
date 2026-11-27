function out = uk_boe_predicts_ecb(opt)
% UK_BOE_PREDICTS_ECB  Do the surprises of the Bank of England predict those of
% the ECB on the days when both decide?
%
% On a shared day the MPC announces at 12:00 London time and the ECB 45 minutes
% later (decision at 12:45, press conference at 13:30 London time). If markets
% learn about the ECB decision from the MPC announcement, the ECB surprise
% should be predictable from the UK surprise of the same day.
%
%   out = uk_boe_predicts_ecb(opt), with the fields of OPT (defaults in brackets)
%   events       'decisions': MPC announcements; 'all': also press conferences ['decisions']
%   first_year, last_year  sample [1999, 2019]
%   ecb_series   EA-MPD columns to be predicted
%                [{'OIS_1M', 'OIS_3M', 'OIS_1Y', 'OIS_2Y', 'DE2Y', 'DE10Y', 'STOXX50', 'EURUSD'}]
%   drop_dates   dates left out [{'2008-10-08'}: the coordinated cut, announced by
%                the two central banks at the same moment]
%   max_gap      for the comparison with other days: largest distance in days
%                between a UK decision and the ECB decision paired with it [35]
%   save_table   [true]
%
% Printed, and stored in OUT:
%   A. shared days: each ECB series, in the decision window, the press-conference
%      window and both, on the UK target, path and QE factors (each per one
%      standard deviation): coefficients, R2 and the p-value of the test that the
%      three coefficients are zero (robust Wald test);
%   B. the same on the UK asset moves in the MPC window (front short-sterling
%      future, 2-year and 10-year gilts, sterling against the dollar, FTSE
%      All-Share);
%   C. the same as A without the largest UK target surprise;
%   D. rank correlations of the UK target factor with each ECB series, which a
%      single large observation cannot produce;
%   E. the comparison: UK decisions that are not on an ECB day, with the next
%      ECB decision and with the previous one (which they cannot have caused);
%   F. size: the absolute ECB surprise on the absolute UK target surprise.
%
% Output: results/output/uk_boe_predicts_ecb.csv.
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('events', 'decisions', 'first_year', 1999, 'last_year', 2019, ...
    'ecb_series', {{'OIS_1M', 'OIS_3M', 'OIS_1Y', 'OIS_2Y', 'DE2Y', 'DE10Y', 'STOXX50', 'EURUSD'}}, 'drop_dates', {{'2008-10-08'}}, 'max_gap', 35, 'save_table', true));
if ~any(strcmp(opt.events, {'decisions', 'all'})), error('uk_boe_predicts_ecb:events', 'events must be ''decisions'' or ''all'''); end
dropd = opt.drop_dates; if ischar(dropd), dropd = {dropd}; end
dropn = zeros(1, numel(dropd)); for i = 1:numel(dropd), dropn(i) = datenum(dropd{i}, 'yyyy-mm-dd'); end
MINN = 15; rows = {}; ES = opt.ecb_series; ns = numel(ES);

% ---- UK events ----
E = uk_mpd(P); dd = E.dd(:); use = isfinite(E.T(:)) & dd >= datenum(opt.first_year, 1, 1) & dd <= datenum(opt.last_year, 12, 31) & ~ismember(dd, dropn);
if strcmp(opt.events, 'decisions'), use = use & E.isMPC(:); end
d = dd(use); ne = numel(d); col = @(nm) pick(E.col(nm), use);
f1 = 100 * col('FSScm1'); tg = pick(E.T(:), use); k = isfinite(f1); tg = tg * sign(corr1(tg(k), f1(k)));
g2 = 100 * col('GB2YT=RR'); pa = pick(E.P(:), use); k = isfinite(g2); pa = pa * sign(corr1(pa(k), g2(k)));
g10 = 100 * col('GB10YT=RR'); qe = pick(E.Q(:), use); k = isfinite(g10) & isfinite(qe); qe = qe * sign(corr1(qe(k), g10(k)));
FAC = [tg, pa, qe]; facn = {'target', 'path', 'QE'};
AST = [f1, g2, g10, col('GBP='), col('.FTAS')]; astn = {'front short sterling', '2-year gilt', '10-year gilt', 'sterling against the dollar', 'FTSE All-Share'};

% ---- ECB events ----
file = fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'); wn = {'decision', 'press conference', 'both windows'};
W = {read_mpd_sheet(file, 'Press Release Window', 'date'), read_mpd_sheet(file, 'Press Conference Window', 'date'), read_mpd_sheet(file, 'Monetary Event Window', 'date')};
ad = W{3}.dn(:); [sh, ia] = ismember(d, ad);
fprintf('UK-MPD %s, %d-%d: %d, of which %d on the day of an ECB decision', strrep(strrep(opt.events, 'decisions', 'MPC announcements'), 'all', 'events'), opt.first_year, opt.last_year, ne, sum(sh));
if ~isempty(dropd), fprintf(' (left out: %s)', strjoin(dropd, ', ')); end
fprintf('\nThe ECB series are in the units of the EA-MPD (basis points for rates, %% for the stock index and the exchange rate).\n\n');
ecb = @(w, nm, idx, g) fill_in(W{w}.v(nm), idx, g, ne);

% ---- A and B: shared days, joint regressions ----
SETS = {'A', 'the UK target, path and QE factors', FAC, facn; 'B', 'the UK asset moves in the MPC window', AST, astn};
np = 0; nt = 0; PA = nan(ns, 3, 2); RA = PA;
for q = 1:2
    Z = SETS{q, 3}; zn = SETS{q, 4};
    fprintf('%s. Shared days: the ECB surprise on %s (each per one standard deviation; robust t in brackets)\n', SETS{q, 1}, SETS{q, 2});
    for w = 1:3
        zs = shorten(zn); fprintf('   ECB %s\n   %-9s %4s', wn{w}, 'series', 'n'); fprintf(' %16s', zs{:}); fprintf(' %6s %8s\n', 'R2', 'p-value');
        for s = 1:ns
            y = ecb(w, ES{s}, ia, sh); [b, t, r2, p, n] = joint(y, Z, sh, MINN);
            if isnan(p), continue; end
            fprintf('   %-9s %4d', ES{s}, n); for j = 1:numel(b), fprintf(' %+8.2f (%4.1f)', b(j), t(j)); end
            fprintf(' %6.2f %8.3f%s\n', r2, p, stars(p)); PA(s, w, q) = p; RA(s, w, q) = r2; nt = nt + 1; np = np + (p < 0.10);
            rows(end + 1, :) = {SETS{q, 1}, wn{w}, ES{s}, n, r2, p}; %#ok<AGROW>
        end
    end
    fprintf('\n');
end
fprintf('   p-values below 0.10 in A and B: %d of %d (about %d expected by chance)\n\n', np, nt, round(0.1 * nt));
out.p = PA; out.r2 = RA; out.ecb_series = ES; out.windows = wn;

% ---- C: without the largest UK target surprise ----
k = find(sh); [~, im] = max(abs(tg(k))); big = k(im); g = sh; g(big) = false;
fprintf('C. As A, without the largest UK target surprise among the shared days (%s)\n   %-9s', datestr(d(big), 29), 'series'); fprintf(' %26s', wn{:}); fprintf('\n');
PC = nan(ns, 3);
for s = 1:ns
    fprintf('   %-9s', ES{s});
    for w = 1:3
        [~, ~, r2, p, n] = joint(ecb(w, ES{s}, ia, g), FAC, g, MINN); PC(s, w) = p;
        if isnan(p), fprintf(' %26s', 'too few'); else, fprintf('   R2 %4.2f, p %5.3f%-3s n %3d', r2, p, stars(p), n); rows(end + 1, :) = {'C', wn{w}, ES{s}, n, r2, p}; end %#ok<AGROW>
    end
    fprintf('\n');
end
fprintf('\n'); out.p_without_largest = PC; out.largest = d(big);

% ---- D: rank correlations ----
fprintf('D. Shared days: rank correlation of the UK target factor with the ECB surprise (t in brackets)\n   %-9s', 'series'); fprintf(' %20s', wn{:}); fprintf('\n');
RK = nan(ns, 3);
for s = 1:ns
    fprintf('   %-9s', ES{s});
    for w = 1:3
        y = ecb(w, ES{s}, ia, sh); k = sh & isfinite(y) & isfinite(tg); n = sum(k);
        if n < MINN, fprintf(' %20s', 'too few'); continue; end
        r = corr1(rnk(tg(k)), rnk(y(k))); RK(s, w) = r; fprintf('       %+5.2f (%4.1f)  ', r, r * sqrt((n - 2) / (1 - r ^ 2)));
        rows(end + 1, :) = {'D', wn{w}, ES{s}, n, r, r * sqrt((n - 2) / (1 - r ^ 2))}; %#ok<AGROW>
    end
    fprintf('\n');
end
fprintf('\n'); out.rank_corr = RK;

% ---- E: other UK decisions, with the next and the previous ECB decision ----
nx = zeros(ne, 1); pv = nx;
for i = find(~sh)'
    j = find(ad > d(i) & ad - d(i) <= opt.max_gap, 1); if ~isempty(j), nx(i) = j; end
    j = find(ad < d(i) & d(i) - ad <= opt.max_gap, 1, 'last'); if ~isempty(j), pv(i) = j; end
end
PAIR = {'the next ECB decision', nx; 'the previous ECB decision', pv}; PE = nan(ns, 2);
fprintf('E. UK decisions that are not on an ECB day: the ECB surprise (both windows) on the three UK factors\n   %-9s', 'series');
for q = 1:2, g = ~sh & PAIR{q, 2} > 0; fprintf(' %34s', sprintf('%s (%d, %.0f days away)', PAIR{q, 1}, sum(g), median(abs(ad(PAIR{q, 2}(g)) - d(g))))); end
fprintf('\n');
for s = 1:ns
    fprintf('   %-9s', ES{s});
    for q = 1:2
        g = ~sh & PAIR{q, 2} > 0; [~, ~, r2, p, n] = joint(ecb(3, ES{s}, PAIR{q, 2}, g), FAC, g, MINN); PE(s, q) = p;
        if isnan(p), fprintf(' %34s', 'too few'); else, fprintf('           R2 %4.2f, p %5.3f%-3s n %3d', r2, p, stars(p), n); rows(end + 1, :) = {'E', PAIR{q, 1}, ES{s}, n, r2, p}; end %#ok<AGROW>
    end
    fprintf('\n');
end
fprintf('\n'); out.p_other_days = PE;

% ---- F: size ----
fprintf('F. Shared days: the absolute ECB surprise on the absolute UK target surprise (per one standard deviation; robust t in brackets)\n   %-9s', 'series'); fprintf(' %20s', wn{:}); fprintf('\n');
SZ = nan(ns, 3);
for s = 1:ns
    fprintf('   %-9s', ES{s});
    for w = 1:3
        y = abs(ecb(w, ES{s}, ia, sh)); k = sh & isfinite(y); n = sum(k);
        if n < MINN, fprintf(' %20s', 'too few'); continue; end
        x = abs(tg(k)) / std(tg(k)); [b, V] = ols_rob(y(k), [ones(n, 1), x]); SZ(s, w) = b(2) / sqrt(V(2, 2)); fprintf('      %+6.2f (%4.1f)  ', b(2), SZ(s, w));
        rows(end + 1, :) = {'F', wn{w}, ES{s}, n, b(2), SZ(s, w)}; %#ok<AGROW>
    end
    fprintf('\n');
end
fprintf('\n'); out.size_t = SZ; out.table = rows; out.dates = d; out.shared = sh;
if opt.save_table
    f = fullfile(P.output, 'uk_boe_predicts_ecb.csv'); fid = fopen(f, 'w'); fprintf(fid, 'test,window_or_pairing,ecb_series,n,r2_or_estimate,p_or_t\n');
    for i = 1:size(rows, 1), fprintf(fid, '%s,"%s",%s,%d,%.5f,%.5f\n', rows{i, :}); end
    fclose(fid); fprintf('saved %s\n', f);
end
end

% ------------------------------------------------------------------------------
function v = pick(x, use), x = x(:); v = x(use); end

function y = fill_in(v, idx, g, ne), y = nan(ne, 1); y(g) = v(idx(g)); end

function c = shorten(c), for i = 1:numel(c), if numel(c{i}) > 16, c{i} = c{i}(1:16); end, end, end

function s = stars(p), if p < 0.01, s = '***'; elseif p < 0.05, s = '**'; elseif p < 0.10, s = '*'; else, s = ''; end, end

function [b, V] = ols_rob(y, X)
b = X \ y; e = y - X * b; V = (X' * X) \ ((X .* e)' * (X .* e)) / (X' * X);
end

function [b, t, r2, p, n] = joint(y, Z, g, minn)
% y on the columns of Z (standardised within the sample) for the events in g:
% slopes, robust t, R2 and the p-value of the robust Wald test that all slopes are zero
k = g & isfinite(y) & all(isfinite(Z), 2); n = sum(k); m = size(Z, 2); b = nan(1, m); t = b; r2 = NaN; p = NaN;
if n < minn + m, return; end
Zs = Z(k, :); Zs = (Zs - mean(Zs, 1)) ./ std(Zs, 0, 1); [c, V] = ols_rob(y(k), [ones(n, 1), Zs]);
b = c(2:end)'; t = b ./ sqrt(diag(V(2:end, 2:end)))'; e = y(k) - [ones(n, 1), Zs] * c; r2 = 1 - sum(e .^ 2) / sum((y(k) - mean(y(k))) .^ 2);
Wd = c(2:end)' * (V(2:end, 2:end) \ c(2:end)); p = 1 - gammainc(Wd / 2, m / 2);
end

function r = rnk(x)
[s, o] = sort(x(:)); n = numel(s); r = zeros(n, 1); i = 1;
while i <= n
    j = i; while j < n && s(j + 1) == s(i), j = j + 1; end
    r(o(i:j)) = (i + j) / 2; i = j + 1;
end
end
