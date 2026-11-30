function S = uk_daily_factor_check(opt)
% UK_DAILY_FACTOR_CHECK  The factors of the UK-MPD rebuilt from daily changes:
% loadings, and how the daily target factor compares with the window one on the
% days shared with the ECB, after an ECB decision earlier in the month and in the
% baseline (neither).
%
%   S = uk_daily_factor_check(opt), with the fields of OPT (defaults in brackets)
%   first_year, last_year   events compared [1997, 2019]
%   exclude      dates left out of the shared days in the comparison [{}]
%   save_table [true]
%
% The daily factors are extracted by UK_FACTORS from UK_DAILY_SURPRISES over all
% events with the seven daily changes, with the rotation and scaling of the
% paper. The comparison regresses the daily factor on the window factor of the
% UK-MPD: a slope of one means that the window factor is fully in the day's
% move of the curve.
%
%   S   .loadings (7-by-3), .names, .share, .F (events-by-3: target, path, QE),
%       .dates, .rows (group, factor, n, correlation, slope, standard error)
% Output: results/output/uk_daily_factor_check.csv.
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('first_year', 1997, 'last_year', 2019, 'exclude', {{}}, 'save_table', true));
E = uk_mpd(P); dd = E.dd(:); dv = datevec(dd); y = dv(:, 1);
[A, nm] = uk_daily_surprises(E, P); [F, info] = uk_factors(E, dd < datenum(2100, 1, 1), struct('surprises', A));
Ae = read_mpd_sheet(fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'), 'Monetary Event Window', 'date'); ed = sort(Ae.dn(:)); ev = datevec(ed); sh = ismember(dd, ed);
eym = 100 * ev(:, 1) + ev(:, 2); uym = 100 * y + dv(:, 2); earlier = arrayfun(@(i) any(eym == uym(i) & ed < dd(i)), (1:numel(dd))');
ex = opt.exclude; if ischar(ex), ex = {ex}; end
keep = true(size(dd)); if ~isempty(ex), keep = ~ismember(dd, cellfun(@(s) datenum(s, 'yyyy-mm-dd'), ex)); end
g = y >= opt.first_year & y <= opt.last_year & all(isfinite(F), 2);
G = {'all events', true(size(dd)); 'shared with the ECB', sh & keep; 'ECB earlier in the month', ~sh & earlier; 'baseline', ~sh & ~earlier};
W = {'target', E.T(:); 'path', E.P(:); 'QE', E.Q(:)};
fprintf('\nFactors from daily changes: %d events with the seven daily changes; the three factors explain %.0f%% of the variance of the standardised changes\n', info.events, 100 * info.share);
fprintf('Loadings (change of each rate per unit of the factor):\n   %-30s %8s %8s %8s\n', '', 'target', 'path', 'QE');
for j = 1:7, fprintf('   %-30s %+8.2f %+8.2f %+8.2f\n', nm{j}, info.loadings(j, 1), info.loadings(j, 2), info.loadings(j, 3)); end
fprintf('\nDaily factor on the window factor of the UK-MPD, events %d-%d (robust standard errors)\n', opt.first_year, opt.last_year);
fprintf('   %-8s %-26s %4s %12s %16s %22s\n', 'factor', 'events', 'n', 'correlation', 'slope', 's.d. window / daily');
S.rows = struct('factor', {}, 'group', {}, 'n', {}, 'corr', {}, 'slope', {}, 'se', {});
for f = 1:3
    for q = 1:size(G, 1)
        k = g & G{q, 2} & isfinite(W{f, 2}); if sum(k) < 10, continue; end
        [b, se] = ols_hc(F(k, f), [ones(sum(k), 1), W{f, 2}(k)]);
        S.rows(end + 1) = struct('factor', W{f, 1}, 'group', G{q, 1}, 'n', sum(k), 'corr', corr1(F(k, f), W{f, 2}(k)), 'slope', b(2), 'se', se(2));
        fprintf('   %-8s %-26s %4d %+12.2f %+9.2f (%.2f) %12.3f / %.3f\n', W{f, 1}, G{q, 1}, sum(k), S.rows(end).corr, b(2), se(2), std(W{f, 2}(k)), std(F(k, f)));
    end
end
S.loadings = info.loadings; S.names = nm; S.share = info.share; S.F = F; S.dates = dd;
if opt.save_table
    f = fullfile(P.output, 'uk_daily_factor_check.csv'); fid = fopen(f, 'w'); fprintf(fid, 'factor,events,n,correlation,slope,se\n');
    for r = S.rows, fprintf(fid, '%s,%s,%d,%.4f,%.4f,%.4f\n', r.factor, r.group, r.n, r.corr, r.slope, r.se); end
    fclose(fid); fprintf('wrote %s\n', f);
end
end
