function S = uk_ecb_level_timing(opt)
% UK_ECB_LEVEL_TIMING  The level and the timing of the Bank of England surprise
% on the days shared with the ECB: does the level part hold until the close?
%
% The window surprise of the short-sterling futures is split into
%   level    the fourth future, the rate expected about a year ahead
%   timing   the front future net of the fourth (residual of a regression over
%            the sample events)
% and the two parts are compared across three groups of events: the days shared
% with the ECB (the MPC speaks at 12:00 London, the ECB at 12:45), the events
% with an ECB decision earlier in the month, and the baseline (neither).
%
%   S = uk_ecb_level_timing(opt), with the fields of OPT (defaults in brackets)
%   first_year, last_year   events used [1997, 2019]
%   exclude      dates left out of the shared days [{'2008-11-06'}]
%   ecb_surprise EA-MPD measures of the ECB surprise in check D, 'window:column'
%                [{'event:OIS_1Y', 'event:DE2Y', 'release:OIS_3M'}]
%   periods      sub-periods of check E, one row each [1997 2000; 2001 2008; 2009 2019]
%   min_level    smallest level surprise, in bp, counted in the sign check [2]
%   make_figure [true], show_figure [true], save_table [true]
%
% A. Size of the two parts by group, all events and those with a Bank Rate change.
% B. The gilt yield after the announcement on the two parts together (MPC
%    announcements): 1- and 2-year yields at the close and five trading days
%    later, with the test that the level part passes through less on shared days
%    than in the baseline.
% C. The rest of the day: the day's change in the yield less the level part of
%    the window. Its correlation with the level part (negative: the window
%    reading is taken back; positive: it is extended) and how often the close
%    has the sign of the window.
% D. Shared days: the rest of the day on the ECB surprise of the same day.
% E. Check B by sub-period, shared days against the others.
% F. In the window: stock prices, sterling and the 10-year gilt on the two parts.
%
%   S   .size, .close, .rest, .ecb, .period, .window (structs), and
%       .day_events.shared, .day_events.baseline : [datenum, change of the 2-year
%       gilt yield over the day, level part, timing part] for the MPC
%       announcements of each group; columns [1 2], [1 3] or [1 4] are the
%       custom_events of uk_braun_var
% Output: results/figures/uk_ecb_level_timing.png and results/output/uk_ecb_level_timing.csv.
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('first_year', 1997, 'last_year', 2019, 'exclude', {{'2008-11-06'}}, 'ecb_surprise', {{'event:OIS_1Y', 'event:DE2Y', 'release:OIS_3M'}}, ...
    'periods', [1997 2000; 2001 2008; 2009 2019], 'min_level', 2, 'make_figure', true, 'show_figure', true, 'save_table', true));
E = uk_mpd(P); dd = E.dd(:); dv = datevec(dd); y = dv(:, 1); mpc = E.isMPC(:);
wsheet = struct('release', 'Press Release Window', 'conference', 'Press Conference Window', 'event', 'Monetary Event Window');
xl = fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'); Ae = read_mpd_sheet(xl, 'Monetary Event Window', 'date'); ed = sort(Ae.dn(:)); ev = datevec(ed); sh = ismember(dd, ed);
eym = 100 * ev(:, 1) + ev(:, 2); uym = 100 * y + dv(:, 2); earlier = arrayfun(@(i) any(eym == uym(i) & ed < dd(i)), (1:numel(dd))');
ex = opt.exclude; if ischar(ex), ex = {ex}; end
keep = true(size(dd)); if ~isempty(ex), keep = ~ismember(dd, cellfun(@(s) datenum(s, 'yyyy-mm-dd'), ex)); end
f1 = 100 * E.col('FSScm1'); f1 = f1(:); f4 = 100 * E.col('FSScm4'); f4 = f4(:);
g = dd < datenum(2099, 1, 1) & y >= opt.first_year & y <= opt.last_year & isfinite(f1) & isfinite(f4);
bt = [ones(sum(g), 1), f4(g)] \ f1(g); tim = f1 - bt(1) - bt(2) * f4; lev = f4;
if isempty(ex), xt = ''; else, xt = sprintf(' (without %s)', strjoin(ex, ', ')); end
G = {['shared with the ECB' xt], sh & keep; 'ECB earlier in the month', ~sh & earlier; 'baseline', ~sh & ~earlier}; nG = size(G, 1);
ptxt = sprintf('%d-%d', opt.first_year, opt.last_year);
fprintf('\nLevel = fourth short-sterling future; timing = front future %+.2f %+.2f x fourth future (%d events, %s). Basis points.\n', -bt(1), -bt(2), sum(g), ptxt);

% ---- A. size ----
U = read_ukmd(fullfile(P.data, 'UKMD', 'UKMD_March_2026', 'raw_uk_md.csv')); br = U.get('BANK_RATE'); dbr = [NaN; diff(br(:))];
[tf, loc] = ismember(uym, U.ym(:)); boe = zeros(numel(dd), 1); boe(tf) = 100 * dbr(loc(tf)); boe(~isfinite(boe)) = 0; boe(~mpc) = 0; mv = boe ~= 0;
fprintf('\nA. Size of the two parts, all events %s: mean absolute value and standard deviation\n', ptxt);
fprintf('   %-42s %6s | %-15s | %-15s | %-44s\n', '', 'events', 'timing', 'level', 'events with a Bank Rate change');
fprintf('   %-42s %6s | %7s %7s | %7s %7s | %6s %14s %14s\n', '', '', 'mean ||', 's.d.', 'mean ||', 's.d.', 'number', 'timing mean ||', 'level mean ||');
S.size = struct('group', {}, 'n', {}, 'timing_abs', {}, 'timing_sd', {}, 'level_abs', {}, 'level_sd', {}, 'n_change', {}, 'timing_abs_change', {}, 'level_abs_change', {});
for q = 1:nG
    k = g & G{q, 2}; km = k & mv;
    S.size(end + 1) = struct('group', G{q, 1}, 'n', sum(k), 'timing_abs', mean(abs(tim(k))), 'timing_sd', std(tim(k)), 'level_abs', mean(abs(lev(k))), 'level_sd', std(lev(k)), ...
        'n_change', sum(km), 'timing_abs_change', mean(abs(tim(km))), 'level_abs_change', mean(abs(lev(km))));
    r = S.size(end); fprintf('   %-42s %6d | %7.2f %7.2f | %7.2f %7.2f | %6d %14.2f %14.2f\n', r.group, r.n, r.timing_abs, r.timing_sd, r.level_abs, r.level_sd, r.n_change, r.timing_abs_change, r.level_abs_change);
end

% ---- B. gilt yields after the announcement ----
Ts = read_table_csv(fullfile(P.data, 'derived', 'uk_yc_short_daily.csv')); Tr = read_table_csv(fullfile(P.data, 'derived', 'uk_yc_real_daily.csv'));
[k1, v1] = tseries(Ts, 'gs1.0'); [k2, v2] = tseries(Tr, 'ns2'); Y = {'gilt 1y', after(k1, v1, dd, 100, [0 5]); 'gilt 2y', after(k2, v2, dd, 100, [0 5])};
gm = g & mpc & all(isfinite(Y{1, 2}), 2) & all(isfinite(Y{2, 2}), 2);
fprintf('\nB. Gilt yield on the two parts together, MPC announcements %s (bp per bp, robust standard errors)\n', ptxt);
fprintf('   %-8s %-42s %4s | %-33s | %-33s\n   %-8s %-42s %4s | %16s %16s | %16s %16s\n', '', '', '', 'at the close of the day', 'five trading days later', '', '', 'n', 'level', 'timing', 'level', 'timing');
S.close = struct('series', {}, 'group', {}, 'n', {}, 'level', {}, 'level_se', {}, 'timing', {}, 'timing_se', {}, 'level_5d', {}, 'level_5d_se', {}, 'timing_5d', {}, 'timing_5d_se', {});
S.close_test = struct('series', {}, 'diff', {}, 'se', {}, 't', {});
for i = 1:2
    M = Y{i, 2};
    for q = 1:nG
        k = gm & G{q, 2}; X = [ones(sum(k), 1), lev(k), tim(k)]; [b0, s0] = ols_hc(M(k, 1), X); [b5, s5] = ols_hc(M(k, 2), X);
        S.close(end + 1) = struct('series', Y{i, 1}, 'group', G{q, 1}, 'n', sum(k), 'level', b0(2), 'level_se', s0(2), 'timing', b0(3), 'timing_se', s0(3), 'level_5d', b5(2), 'level_5d_se', s5(2), 'timing_5d', b5(3), 'timing_5d_se', s5(3));
        fprintf('   %-8s %-42s %4d | %+7.2f (%.2f)   %+7.2f (%.2f)   | %+7.2f (%.2f)   %+7.2f (%.2f)\n', Y{i, 1}, G{q, 1}, sum(k), b0(2), s0(2), b0(3), s0(3), b5(2), s5(2), b5(3), s5(3));
    end
    k = gm & (G{1, 2} | G{3, 2}); s = double(G{1, 2}(k)); [b, se] = ols_hc(M(k, 1), [ones(sum(k), 1), s, lev(k), tim(k), s .* lev(k), s .* tim(k)]);
    S.close_test(end + 1) = struct('series', Y{i, 1}, 'diff', b(5), 'se', se(5), 't', b(5) / se(5));
    fprintf('   %-8s level part at the close, shared days less baseline: %+.2f (%.2f), t = %+.1f\n', Y{i, 1}, b(5), se(5), b(5) / se(5));
end

% ---- C. the rest of the day ----
fprintf('\nC. The rest of the day (the day''s change in the yield less the level part of the window), MPC announcements %s\n', ptxt);
fprintf('   %-42s %4s | %-31s | %-31s | %s\n', '', 'n', 'gilt 1y: s.d., corr with level', 'gilt 2y: s.d., corr with level', sprintf('2y close has the sign of the level part (|level| >= %g bp)', opt.min_level));
S.rest = struct('group', {}, 'n', {}, 'sd_1y', {}, 'corr_1y', {}, 'sd_2y', {}, 'corr_2y', {}, 'same_sign', {}, 'n_sign', {});
for q = 1:nG
    k = gm & G{q, 2}; r1 = Y{1, 2}(k, 1) - lev(k); r2 = Y{2, 2}(k, 1) - lev(k); kb = k & abs(lev) >= opt.min_level;
    S.rest(end + 1) = struct('group', G{q, 1}, 'n', sum(k), 'sd_1y', std(r1), 'corr_1y', corr1(r1, lev(k)), 'sd_2y', std(r2), 'corr_2y', corr1(r2, lev(k)), 'same_sign', mean(sign(Y{2, 2}(kb, 1)) == sign(lev(kb))), 'n_sign', sum(kb));
    r = S.rest(end); fprintf('   %-42s %4d | %14.1f %+15.2f | %14.1f %+15.2f | %.0f%% of %d\n', r.group, r.n, r.sd_1y, r.corr_1y, r.sd_2y, r.corr_2y, 100 * r.same_sign, r.n_sign);
end

% ---- D. the rest of the day and the ECB ----
es = opt.ecb_surprise; if ischar(es), es = {es}; end
fprintf('\nD. Shared days%s: the rest of the day on the ECB surprise of the same day (bp per bp)\n', xt);
S.ecb = struct('series', {}, 'measure', {}, 'n', {}, 'b', {}, 'se', {}, 'r2', {});
for j = 1:numel(es)
    tk = strsplit(es{j}, ':'); if numel(tk) ~= 2 || ~isfield(wsheet, tk{1}), error('uk_ecb_level_timing:ecb', 'ecb_surprise: write ''window:column'''); end
    Am = read_mpd_sheet(xl, wsheet.(tk{1}), 'date'); vm = Am.v(tk{2}); vm = vm(:); x = nan(numel(dd), 1); [tf, loc] = ismember(dd, Am.dn(:)); x(tf) = vm(loc(tf));
    for i = 1:2
        k = gm & G{1, 2} & isfinite(x); r = Y{i, 2}(k, 1) - lev(k); X = [ones(sum(k), 1), x(k)]; [b, se] = ols_hc(r, X);
        S.ecb(end + 1) = struct('series', Y{i, 1}, 'measure', es{j}, 'n', sum(k), 'b', b(2), 'se', se(2), 'r2', 1 - var(r - X * b) / var(r));
        fprintf('   %-8s on %-18s n = %3d : %+.2f (%.2f), R2 %.2f\n', Y{i, 1}, strrep(es{j}, '_', ' '), sum(k), b(2), se(2), S.ecb(end).r2);
    end
end

% ---- E. by sub-period ----
fprintf('\nE. Level part at the close by sub-period, MPC announcements (bp per bp; correlation of the rest of the day with the level part)\n');
fprintf('   %-10s %-42s %4s | %-26s | %-26s | %s\n', '', '', 'n', 'gilt 1y', 'gilt 2y', 's.d. of the level part');
S.period = struct('period', {}, 'group', {}, 'n', {}, 'b_1y', {}, 'se_1y', {}, 'corr_1y', {}, 'b_2y', {}, 'se_2y', {}, 'corr_2y', {}, 'level_sd', {});
G2 = {G{1, 1}, G{1, 2}; 'not shared', ~sh};
for p = 1:size(opt.periods, 1)
    for q = 1:2
        k = gm & G2{q, 2} & y >= opt.periods(p, 1) & y <= opt.periods(p, 2); pn = sprintf('%d-%d', opt.periods(p, 1), opt.periods(p, 2));
        if sum(k) < 12, fprintf('   %-10s %-42s %4d | too few\n', pn, G2{q, 1}, sum(k)); continue; end
        X = [ones(sum(k), 1), lev(k), tim(k)]; [b1, s1] = ols_hc(Y{1, 2}(k, 1), X); [b2, s2] = ols_hc(Y{2, 2}(k, 1), X);
        S.period(end + 1) = struct('period', pn, 'group', G2{q, 1}, 'n', sum(k), 'b_1y', b1(2), 'se_1y', s1(2), 'corr_1y', corr1(Y{1, 2}(k, 1) - lev(k), lev(k)), 'b_2y', b2(2), 'se_2y', s2(2), 'corr_2y', corr1(Y{2, 2}(k, 1) - lev(k), lev(k)), 'level_sd', std(lev(k)));
        r = S.period(end); fprintf('   %-10s %-42s %4d | %+6.2f (%.2f), corr %+.2f | %+6.2f (%.2f), corr %+.2f | %.1f\n', pn, r.group, r.n, r.b_1y, r.se_1y, r.corr_1y, r.b_2y, r.se_2y, r.corr_2y, r.level_sd);
    end
end

% ---- F. in the window ----
W = {'FTSE All-Share (%)', E.col('.FTAS'), 10; 'euro per pound (%)', -E.col('EURGBP='), 10; 'dollar per pound (%)', E.col('GBP='), 10; 'gilt 10y (bp)', 100 * E.col('GB10YT=RR'), 1};
fprintf('\nF. In the window on the two parts together, all events %s (per 10 bp for stocks and sterling, per bp for the gilt)\n', ptxt);
S.window = struct('series', {}, 'group', {}, 'n', {}, 'level', {}, 'level_se', {}, 'timing', {}, 'timing_se', {});
for i = 1:size(W, 1)
    w = W{i, 2}(:);
    for q = 1:nG
        k = g & G{q, 2} & isfinite(w); [b, se] = ols_hc(w(k), [ones(sum(k), 1), lev(k) / W{i, 3}, tim(k) / W{i, 3}]);
        S.window(end + 1) = struct('series', W{i, 1}, 'group', G{q, 1}, 'n', sum(k), 'level', b(2), 'level_se', se(2), 'timing', b(3), 'timing_se', se(3));
        fprintf('   %-22s %-42s n = %3d | level %+.2f (%.2f) | timing %+.2f (%.2f)\n', W{i, 1}, G{q, 1}, sum(k), b(2), se(2), b(3), se(3));
    end
end

kj = g & mpc & sh & isfinite(Y{2, 2}(:, 1)); kb = g & mpc & G{3, 2} & isfinite(Y{2, 2}(:, 1));
S.day_events = struct('shared', [dd(kj), Y{2, 2}(kj, 1), lev(kj), tim(kj)], 'baseline', [dd(kb), Y{2, 2}(kb, 1), lev(kb), tim(kb)]);
S.level = lev; S.timing = tim; S.dates = dd; S.groups = G;

if opt.save_table
    f = fullfile(P.output, 'uk_ecb_level_timing.csv'); fid = fopen(f, 'w'); fprintf(fid, 'table,series,group,n,level,level_se,timing,timing_se\n');
    for r = S.size, fprintf(fid, 'mean absolute value (bp),all events,%s,%d,%.4f,,%.4f,\nmean absolute value (bp),Bank Rate changes,%s,%d,%.4f,,%.4f,\n', r.group, r.n, r.level_abs, r.timing_abs, r.group, r.n_change, r.level_abs_change, r.timing_abs_change); end
    for r = S.close, fprintf(fid, 'close of the day,%s,%s,%d,%.4f,%.4f,%.4f,%.4f\nfive days later,%s,%s,%d,%.4f,%.4f,%.4f,%.4f\n', r.series, r.group, r.n, r.level, r.level_se, r.timing, r.timing_se, r.series, r.group, r.n, r.level_5d, r.level_5d_se, r.timing_5d, r.timing_5d_se); end
    for r = S.close_test, fprintf(fid, 'close of the day: shared less baseline,%s,,,%.4f,%.4f,,\n', r.series, r.diff, r.se); end
    for r = S.rest, fprintf(fid, 'rest of the day: correlation with the level part,gilt 1y,%s,%d,%.4f,,,\nrest of the day: correlation with the level part,gilt 2y,%s,%d,%.4f,,,\n', r.group, r.n, r.corr_1y, r.group, r.n, r.corr_2y); end
    for r = S.ecb, fprintf(fid, 'rest of the day on the ECB surprise (%s),%s,shared,%d,%.4f,%.4f,,\n', r.measure, r.series, r.n, r.b, r.se); end
    for r = S.period, fprintf(fid, 'close of the day %s,gilt 1y,%s,%d,%.4f,%.4f,,\nclose of the day %s,gilt 2y,%s,%d,%.4f,%.4f,,\n', r.period, r.group, r.n, r.b_1y, r.se_1y, r.period, r.group, r.n, r.b_2y, r.se_2y); end
    for r = S.window, fprintf(fid, 'in the window,%s,%s,%d,%.4f,%.4f,%.4f,%.4f\n', r.series, r.group, r.n, r.level, r.level_se, r.timing, r.timing_se); end
    fclose(fid); fprintf('wrote %s\n', f);
end
D = struct('lev', lev, 'y2', Y{2, 2}(:, 1), 'k', {{gm & G{1, 2}, gm & G{3, 2}}}, 'names', {{G{1, 1}, 'baseline: no ECB decision that day or earlier in the month'}}, 'b', [S.close(4).level, S.close(6).level], 'se', [S.close(4).level_se, S.close(6).level_se], 'ptxt', ptxt);
if opt.make_figure
    Wd = 10.5; Hh = 5.0; f = figure('visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0 0 Wd Hh], 'PaperUnits', 'inches', 'PaperPosition', [0 0 Wd Hh], 'PaperSize', [Wd Hh]);
    draw(f, D); out = fullfile(P.figures, 'uk_ecb_level_timing.png'); print(f, out, '-dpng', '-r130'); close(f); fprintf('saved %s\n', out);
end
if opt.show_figure
    f = figure('Color', 'w', 'Name', 'Does the level part hold until the close?', 'NumberTitle', 'off', 'Units', 'normalized', 'OuterPosition', [0.1 0.2 0.75 0.6]); draw(f, D); drawnow;
end
end

function M = after(k, v, dates, sc, H)
% change from the close before each date to the close H trading days after it
[k, o] = sort(k); v = v(o); M = nan(numel(dates), numel(H)); [tf, j] = ismember(dates, k);
for i = find(tf(:) & j(:) > 1 & j(:) + max(H) <= numel(k))'
    if k(j(i)) - k(j(i) - 1) <= 5, M(i, :) = sc * (v(j(i) + H) - v(j(i) - 1))'; end
end
end

function draw(f, D)
navy = hex2rgb('#17365d'); orange = hex2rgb('#d95319'); ink = hex2rgb('#333333'); grey = hex2rgb('#b9c2ce'); cols = {orange, navy};
lim = 5 * ceil(max(abs([D.lev(D.k{1} | D.k{2}); D.y2(D.k{1} | D.k{2})])) / 5);
for p = 1:2
    ax = axes('Parent', f, 'Position', [0.08 + (p - 1) * 0.48, 0.13, 0.4, 0.66]); hold(ax, 'on'); k = D.k{p};
    plot(ax, [-lim lim], [0 0], '-', 'Color', grey); plot(ax, [0 0], [-lim lim], '-', 'Color', grey); h1 = plot(ax, [-lim lim], [-lim lim], '--', 'Color', grey, 'LineWidth', 1);
    plot(ax, D.lev(k), D.y2(k), 'o', 'Color', cols{p}, 'MarkerFaceColor', cols{p}, 'MarkerSize', 3.5);
    bb = [ones(sum(k), 1), D.lev(k)] \ D.y2(k); h2 = plot(ax, [-lim lim], bb(1) + bb(2) * [-lim lim], '-', 'Color', cols{p}, 'LineWidth', 1.6);
    set(ax, 'XLim', [-lim lim], 'YLim', [-lim lim], 'FontSize', 8, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out');
    xlabel(ax, 'level part of the surprise in the window (bp)', 'FontSize', 9, 'Color', ink); if p == 1, ylabel(ax, 'change of the 2-year gilt yield over the day (bp)', 'FontSize', 9, 'Color', ink); end
    title(ax, sprintf('%s (%d announcements)', D.names{p}, sum(k)), 'FontSize', 9, 'FontWeight', 'normal', 'Color', ink);
    legend(ax, [h2 h1], {sprintf('fitted line; with the timing part held fixed: %.2f (s.e. %.2f)', D.b(p), D.se(p)), 'one for one'}, 'Location', 'northwest', 'Box', 'off', 'FontSize', 8);
end
annotation(f, 'textbox', [0.01 0.9 0.98 0.09], 'String', sprintf('Does the level of the Bank of England surprise hold until the close? MPC announcements %s', D.ptxt), 'EdgeColor', 'none', 'FontSize', 12, 'FontWeight', 'bold', 'Color', navy, 'Interpreter', 'none');
end
