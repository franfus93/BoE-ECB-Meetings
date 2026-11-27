function S = uk_ecb_inflation(opt)
% UK_ECB_INFLATION  Does the bank that speaks first reveal news about (global)
% inflation? Two checks on the MPC announcements, by the order of the MPC and ECB
% decisions (same day, the MPC first; ECB 1 to NEAR days before; no recent ECB
% decision).
%
%   S = uk_ecb_inflation(opt), with the fields of OPT (defaults in brackets)
%   first_year, last_year   MPC announcements used [1999, 2019]
%   near         days: an ECB decision at most this many days before counts as
%                recent [10]
%   exclude      dates left out of a second row for the shared days [{'2008-11-06'}]
%   oil_days     trading days over which the oil price change before the meeting
%                is measured [20 60]
%   ecb_surprises  EA-MPD measures of the ECB surprise in check 3, 'window:column'
%                with window 'release', 'conference' or 'event'
%                [{'event:DE2Y', 'release:OIS_3M'}]
%   subperiods   cell array of [first last]: check 3 is repeated on these years for
%                the 5-year break-even, real and nominal yields
%                [{[1999 2002], [2003 2007], [2008 2019]}]
%   make_figure [true], show_figure [true], save_table [true]
%
% 1. Implied inflation. Change of the break-even rates (3, 5, 10 years and the
%    5-year forward rate; Bank of England curves, RPI-linked gilts), of the 5-year
%    real yield and of the 5-year nominal yield on the target factor: one day,
%    and two days (the gilt market completes its reaction to a shared-day
%    surprise on the next day). If the first speaker reveals inflation news, a
%    tightening surprise lowers implied inflation less, or raises it, when the
%    MPC speaks first. Note: the RPI includes mortgage interest payments, so
%    short break-evens rise mechanically with Bank Rate; the 10-year and the
%    forward rate are the cleaner measures.
% 2. Oil before the meeting. The target factor on the change of the Brent price
%    over the days before (data/licensed/brent_daily.csv; skipped without it),
%    and the same for the ECB surprise (3-month OIS, release window) by whether
%    the ECB or the MPC spoke first.
%
% 3. UK implied inflation after the ECB. Change of the same UK series on the ECB
%    surprise, on the ECB decision days: those without an MPC announcement (all;
%    those on which the ECB spoke first; those with the MPC 1 to NEAR days
%    before) and the shared days, where the BoE target factor is also in the
%    regression. The ECB decides at 12:45 London, before the London close, so the
%    one-day change contains it. If the ECB reveals inflation news common to the
%    two economies when it speaks first, a tightening surprise raises UK implied
%    inflation on those days, or lowers it less than on the others. The caveat
%    on short break-evens holds here too: UK rates rise with the ECB surprise.
%
%   S   .breakeven, .oil_boe, .oil_ecb, .uk_after_ecb (structs with group, n, b, se)
% Output: results/figures/uk_ecb_inflation.png, uk_ecb_inflation_after_ecb.png (check 3)
% and results/output/uk_ecb_inflation.csv.
% The proxy VAR with the oil price and with prices without energy: ecb_inflation.m.
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('first_year', 1999, 'last_year', 2019, 'near', 10, 'exclude', {{'2008-11-06'}}, 'oil_days', [20 60], 'ecb_surprises', {{'event:DE2Y', 'release:OIS_3M'}}, 'subperiods', {{[1999 2002], [2003 2007], [2008 2019]}}, 'make_figure', true, 'show_figure', true, 'save_table', true));
E = uk_mpd(P); dd = E.dd(:); mpc = E.isMPC(:); tb = 100 * E.T(:); dv = datevec(dd); y = dv(:, 1);
xl = fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'); Ae = read_mpd_sheet(xl, 'Monetary Event Window', 'date'); ed = sort(Ae.dn(:));
since = arrayfun(@(t) t - max([ed(ed <= t); -Inf]), dd); nr = opt.near;
ex = opt.exclude; if ischar(ex), ex = {ex}; end
keep = true(size(dd)); if ~isempty(ex), keep = ~ismember(dd, cellfun(@(s) datenum(s, 'yyyy-mm-dd'), ex)); end
g = mpc & y >= opt.first_year & y <= opt.last_year & isfinite(tb); ptxt = sprintf('%d-%d', opt.first_year, opt.last_year);
D = {'same day (the MPC first)', since == 0; 'same day, without the excluded dates', since == 0 & keep; sprintf('ECB 1-%d days before', nr), since >= 1 & since <= nr; 'no recent ECB decision', since > nr};
if isempty(ex), D(2, :) = []; end

% ---- 1. implied inflation ----
T = read_table_csv(fullfile(P.data, 'derived', 'uk_yc_real_daily.csv'));
V = {'is3', 'break-even, 3 years'; 'is5', 'break-even, 5 years'; 'is10', 'break-even, 10 years'; 'if5', 'forward inflation, 5 years'; 'rs5', 'real yield, 5 years'; 'ns5', 'nominal yield, 5 years'};
S.breakeven = struct('series', {}, 'group', {}, 'n', {}, 'b', {}, 'se', {});
fprintf('\n1. Change of implied inflation and yields on the target factor (bp per bp), MPC announcements %s\n   %-28s %-38s %4s %18s %18s\n', ptxt, 'series', 'last ECB decision', 'n', 'one day', 'two days');
for i = 1:size(V, 1)
    [k, v] = tseries(T, V{i, 1}); M = two_day(k, v, dd);
    for q = 1:size(D, 1)
        ok = g & D{q, 2} & all(isfinite(M), 2); X = [ones(sum(ok), 1), tb(ok)]; [b1, s1] = ols_hc(M(ok, 1), X); [b2, s2] = ols_hc(M(ok, 2), X);
        S.breakeven(end + 1) = struct('series', V{i, 2}, 'group', D{q, 1}, 'n', sum(ok), 'b', [b1(2) b2(2)], 'se', [s1(2) s2(2)]);
        fprintf('   %-28s %-38s %4d %+9.2f (%.2f)   %+9.2f (%.2f)\n', V{i, 2}, D{q, 1}, sum(ok), b1(2), s1(2), b2(2), s2(2));
    end
end

% ---- 2. oil before the meeting ----
S.oil_boe = struct('days', {}, 'group', {}, 'n', {}, 'b', {}, 'se', {}); S.oil_ecb = S.oil_boe;
fb = fullfile(P.licensed, 'brent_daily.csv');
if exist(fb, 'file')
    [kb, vb] = tseries(read_table_csv(fb), 'close'); Ar = read_mpd_sheet(xl, 'Press Release Window', 'date');
    v3 = Ar.v('OIS_3M'); v3 = v3(:); e3 = nan(numel(ed), 1); [tf, loc] = ismember(ed, Ar.dn(:)); e3(tf) = v3(loc(tf));
    mpcd = sort(dd(mpc & dd < datenum(2099, 1, 1))); ev = datevec(ed); gy = ev(:, 1) >= opt.first_year & ev(:, 1) <= opt.last_year; sh = ismember(ed, mpcd);
    sM = arrayfun(@(t) t - max([mpcd(mpcd < t); -Inf]), ed);
    De = {'shared day (the MPC first)', sh; 'the ECB spoke first', ~sh & sM > nr; sprintf('the MPC 1-%d days before', nr), ~sh & sM <= nr};
    fprintf('\n2. Surprise (bp) on the change of the Brent price before the meeting, per 10%% (robust standard errors)\n');
    for n = opt.oil_days(:)'
        po = pre_change(kb, vb, dd, n) / 10; pe = pre_change(kb, vb, ed, n) / 10;
        for q = 1:size(D, 1)
            ok = g & D{q, 2} & isfinite(po); [b, se] = ols_hc(tb(ok), [ones(sum(ok), 1), po(ok)]); S.oil_boe(end + 1) = struct('days', n, 'group', D{q, 1}, 'n', sum(ok), 'b', b(2), 'se', se(2));
            fprintf('   BoE target factor, oil over %2d days, %-38s %4d %+7.2f (%.2f)\n', n, D{q, 1}, sum(ok), b(2), se(2));
        end
        for q = 1:3
            ok = gy & De{q, 2} & isfinite(pe) & isfinite(e3); [b, se] = ols_hc(e3(ok), [ones(sum(ok), 1), pe(ok)]); S.oil_ecb(end + 1) = struct('days', n, 'group', De{q, 1}, 'n', sum(ok), 'b', b(2), 'se', se(2));
            fprintf('   ECB 3-month OIS,   oil over %2d days, %-38s %4d %+7.2f (%.2f)\n', n, De{q, 1}, sum(ok), b(2), se(2));
        end
    end
else
    fprintf('\n2. Oil before the meeting: skipped, %s not found\n', fb);
end

% ---- 3. UK implied inflation after the ECB announcements ----
wsheet = struct('release', 'Press Release Window', 'conference', 'Press Conference Window', 'event', 'Monetary Event Window');
es = opt.ecb_surprises; if ischar(es), es = {es}; end
mpcd = sort(dd(mpc & dd < datenum(2099, 1, 1))); ev = datevec(ed); gy = ev(:, 1) >= opt.first_year & ev(:, 1) <= opt.last_year; sh = ismember(ed, mpcd);
sM = arrayfun(@(t) t - max([mpcd(mpcd < t); -Inf]), ed); tbe = nan(numel(ed), 1); [tf, loc] = ismember(ed, dd(mpc)); tbm = tb(mpc); tbe(tf) = tbm(loc(tf));
keepe = true(size(ed)); if ~isempty(ex), keepe = ~ismember(ed, cellfun(@(s) datenum(s, 'yyyy-mm-dd'), ex)); end
G3 = {'ECB days without an MPC announcement', ~sh; '  the ECB spoke first', ~sh & sM > nr; sprintf('  the MPC 1-%d days before', nr), ~sh & sM <= nr; 'shared days (with the BoE target factor)', sh; ...
      'shared days, without the excluded dates', sh & keepe};
if isempty(ex), G3(5, :) = []; end
S.uk_after_ecb = struct('ecb', {}, 'series', {}, 'group', {}, 'n', {}, 'b', {}, 'se', {});
for m = 1:numel(es)
    tk = strsplit(es{m}, ':'); if numel(tk) ~= 2 || ~isfield(wsheet, tk{1}), error('uk_ecb_inflation:ecb', 'ecb_surprises: write ''window:column'', window ''release'', ''conference'' or ''event'''); end
    Am = read_mpd_sheet(xl, wsheet.(tk{1}), 'date'); vm = Am.v(tk{2}); vm = vm(:); if all(~isfinite(vm)), error('uk_ecb_inflation:ecb', 'no column %s in the EA-MPD', tk{2}); end
    xe = nan(numel(ed), 1); [tf, loc] = ismember(ed, Am.dn(:)); xe(tf) = vm(loc(tf));
    fprintf('\n3. UK implied inflation and yields on the ECB surprise (%s, %s window; bp per bp), ECB decision days %s\n   %-28s %-42s %4s %18s %18s\n', ...
            strrep(tk{2}, '_', ' '), tk{1}, ptxt, 'UK series', 'ECB decision day', 'n', 'one day', 'two days');
    for i = 1:size(V, 1)
        [k, v] = tseries(T, V{i, 1}); M = two_day(k, v, ed);
        for q = 1:size(G3, 1)
            ok = gy & G3{q, 2} & all(isfinite(M), 2) & isfinite(xe); X = [ones(sum(ok), 1), xe(ok)];
            if q >= 4, ok = ok & isfinite(tbe); X = [ones(sum(ok), 1), xe(ok), tbe(ok)]; end
            [b1, s1] = ols_hc(M(ok, 1), X); [b2, s2] = ols_hc(M(ok, 2), X);
            S.uk_after_ecb(end + 1) = struct('ecb', es{m}, 'series', V{i, 2}, 'group', G3{q, 1}, 'n', sum(ok), 'b', [b1(2) b2(2)], 'se', [s1(2) s2(2)]);
            fprintf('   %-28s %-42s %4d %+9.2f (%.2f)   %+9.2f (%.2f)\n', V{i, 2}, G3{q, 1}, sum(ok), b1(2), s1(2), b2(2), s2(2));
        end
    end
    if m == 1 && ~isempty(opt.subperiods)                 % by sub-period, first measure of the ECB surprise
        [k, v] = tseries(T, 'is5'); Mb = two_day(k, v, ed); [k, v] = tseries(T, 'rs5'); Mr = two_day(k, v, ed); [k, v] = tseries(T, 'ns5'); Mn = two_day(k, v, ed);
        S.uk_after_ecb_periods = struct('years', {}, 'group', {}, 'n', {}, 'breakeven', {}, 'real', {}, 'nominal', {});
        fprintf('   By sub-period, one-day change of the 5-year rates on the ECB surprise (bp per bp)\n   %-10s %-42s %4s %16s %16s %16s\n', 'years', 'ECB decision day', 'n', 'break-even', 'real yield', 'nominal yield');
        for pp = 1:numel(opt.subperiods)
            yy = opt.subperiods{pp};
            for q = 2:4
                ok = G3{q, 2} & ev(:, 1) >= yy(1) & ev(:, 1) <= yy(end) & isfinite(Mb(:, 1)) & isfinite(Mr(:, 1)) & isfinite(Mn(:, 1)) & isfinite(xe); n = sum(ok);
                if n < 6, fprintf('   %d-%d  %-42s %4d   (too few)\n', yy(1), yy(end), strtrim(G3{q, 1}), n); continue; end
                X = [ones(n, 1), xe(ok)]; [ba, sa] = ols_hc(Mb(ok, 1), X); [bb, sb] = ols_hc(Mr(ok, 1), X); [bc, sc] = ols_hc(Mn(ok, 1), X);
                S.uk_after_ecb_periods(end + 1) = struct('years', yy, 'group', strtrim(G3{q, 1}), 'n', n, 'breakeven', [ba(2) sa(2)], 'real', [bb(2) sb(2)], 'nominal', [bc(2) sc(2)]);
                fprintf('   %d-%d  %-42s %4d %+8.2f (%.2f)  %+8.2f (%.2f)  %+8.2f (%.2f)\n', yy(1), yy(end), strtrim(G3{q, 1}), n, ba(2), sa(2), bb(2), sb(2), bc(2), sc(2));
            end
        end
    end
end

if opt.save_table
    f = fullfile(P.output, 'uk_ecb_inflation.csv'); fid = fopen(f, 'w'); fprintf(fid, 'table,series,group,n,b_1,se_1,b_2,se_2\n');
    for r = S.breakeven, fprintf(fid, 'on the target factor (one day; two days),%s,"%s",%d,%.4f,%.4f,%.4f,%.4f\n', r.series, r.group, r.n, r.b(1), r.se(1), r.b(2), r.se(2)); end
    for r = S.oil_boe, fprintf(fid, 'BoE target on oil per 10%%,oil over %d days,"%s",%d,%.4f,%.4f,,\n', r.days, r.group, r.n, r.b, r.se); end
    for r = S.oil_ecb, fprintf(fid, 'ECB OIS 3M on oil per 10%%,oil over %d days,"%s",%d,%.4f,%.4f,,\n', r.days, r.group, r.n, r.b, r.se); end
    for r = S.uk_after_ecb, fprintf(fid, 'UK series on the ECB surprise %s (one day; two days),%s,"%s",%d,%.4f,%.4f,%.4f,%.4f\n', r.ecb, r.series, strtrim(r.group), r.n, r.b(1), r.se(1), r.b(2), r.se(2)); end
    fclose(fid); fprintf('wrote %s\n', f);
end
if opt.make_figure
    W = 13.6; Hh = 4.8; f = figure('visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0 0 W Hh], 'PaperUnits', 'inches', 'PaperPosition', [0 0 W Hh], 'PaperSize', [W Hh]);
    draw(f, S, D(:, 1), ptxt); out = fullfile(P.figures, 'uk_ecb_inflation.png'); print(f, out, '-dpng', '-r130'); close(f); fprintf('saved %s\n', out);
end
if opt.make_figure
    W = 13.6; Hh = 4.8; f = figure('visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0 0 W Hh], 'PaperUnits', 'inches', 'PaperPosition', [0 0 W Hh], 'PaperSize', [W Hh]);
    draw_ecb(f, S, G3(:, 1), es{1}, ptxt); out = fullfile(P.figures, 'uk_ecb_inflation_after_ecb.png'); print(f, out, '-dpng', '-r130'); close(f); fprintf('saved %s\n', out);
end
if opt.show_figure
    f = figure('Color', 'w', 'Name', 'UK implied inflation after the ECB', 'NumberTitle', 'off', 'Units', 'normalized', 'OuterPosition', [0.04 0.2 0.92 0.55]); draw_ecb(f, S, G3(:, 1), es{1}, ptxt); drawnow;
end
if opt.show_figure
    f = figure('Color', 'w', 'Name', 'Inflation news by the order of the decisions', 'NumberTitle', 'off', 'Units', 'normalized', 'OuterPosition', [0.04 0.25 0.92 0.55]); draw(f, S, D(:, 1), ptxt); drawnow;
end
end

function M = two_day(k, v, dates)
% change in basis points from the previous close to the close of the day, and to the next close
[k, o] = sort(k); v = v(o); M = nan(numel(dates), 2); [tf, j] = ismember(dates, k);
for i = find(tf(:) & j(:) > 1 & j(:) < numel(k))'
    if k(j(i)) - k(j(i) - 1) <= 5 && k(j(i) + 1) - k(j(i)) <= 5, M(i, :) = 100 * [v(j(i)) - v(j(i) - 1), v(j(i) + 1) - v(j(i) - 1)]; end
end
end

function c = pre_change(k, v, dates, n)
% log change in per cent over the N trading days ending the day before each date
[k, o] = sort(k); v = v(o); c = nan(numel(dates), 1);
for i = 1:numel(dates)
    j = find(k < dates(i), 1, 'last'); if ~isempty(j) && j - n >= 1 && dates(i) - k(j) <= 5, c(i) = 100 * (log(v(j)) - log(v(j - n))); end
end
end

function draw(f, S, groups, ptxt)
navy = hex2rgb('#17365d'); orange = hex2rgb('#d95319'); ink = hex2rgb('#333333'); grey = hex2rgb('#b9c2ce'); green = hex2rgb('#4d7a3a');
cols = {orange, hex2rgb('#f0b79c'), navy, green}; if numel(groups) == 3, cols = {orange, navy, green}; end
ser = {'break-even, 3 years', 'break-even, 5 years', 'break-even, 10 years', 'forward inflation, 5 years'}; ng = numel(groups);
ax = axes('Parent', f, 'Position', [0.06 0.16 0.56 0.62]); hold(ax, 'on'); hh = zeros(1, ng);
for i = 1:numel(ser)
    for q = 1:ng
        r = S.breakeven(strcmp({S.breakeven.series}, ser{i}) & strcmp({S.breakeven.group}, groups{q})); x = i + (q - (ng + 1) / 2) * 0.17;
        plot(ax, [x x], r.b(2) + 1.96 * r.se(2) * [-1 1], '-', 'Color', cols{q}, 'LineWidth', 1.5); hh(q) = plot(ax, x, r.b(2), 'o', 'Color', cols{q}, 'MarkerFaceColor', cols{q}, 'MarkerSize', 5);
    end
end
plot(ax, [0.4 numel(ser) + 0.6], [0 0], '-', 'Color', grey);
set(ax, 'XLim', [0.4 numel(ser) + 0.6], 'XTick', 1:numel(ser), 'XTickLabel', ser, 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
ylabel(ax, 'bp per bp of the target factor', 'FontSize', 9, 'Color', ink); legend(ax, hh, groups, 'Location', 'southwest', 'Box', 'off', 'FontSize', 8);
title(ax, sprintf('a. Two-day change of implied inflation on the target factor, %s (95%% intervals)', ptxt), 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
ax2 = axes('Parent', f, 'Position', [0.70 0.16 0.28 0.62]); hold(ax2, 'on');
if ~isempty(S.oil_boe)
    dmax = max([S.oil_boe.days]); r = S.oil_boe([S.oil_boe.days] == dmax);
    for q = 1:numel(r), plot(ax2, [q q], r(q).b + 1.96 * r(q).se * [-1 1], '-', 'Color', cols{q}, 'LineWidth', 1.5); plot(ax2, q, r(q).b, 'o', 'Color', cols{q}, 'MarkerFaceColor', cols{q}, 'MarkerSize', 5); end
    plot(ax2, [0.4 numel(r) + 0.6], [0 0], '-', 'Color', grey);
    set(ax2, 'XLim', [0.4 numel(r) + 0.6], 'XTick', [], 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
    ylabel(ax2, 'bp per 10% rise of the oil price', 'FontSize', 9, 'Color', ink);
    title(ax2, sprintf('b. Target factor on the oil price change of the %d days before', dmax), 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
else
    set(ax2, 'Visible', 'off'); text(0.5, 0.5, 'oil: data/licensed/brent\_daily.csv not found', 'Parent', ax2, 'HorizontalAlignment', 'center', 'Color', ink);
end
annotation(f, 'textbox', [0.01 0.89 0.98 0.09], 'String', 'Does the first speaker reveal inflation news? Implied inflation and oil by the order of the MPC and ECB decisions', 'EdgeColor', 'none', 'FontSize', 12, 'FontWeight', 'bold', 'Color', navy, 'Interpreter', 'none');
try, set([ax ax2], 'GridColor', grey); catch, end
end

function draw_ecb(f, S, groups, es, ptxt)
navy = hex2rgb('#17365d'); orange = hex2rgb('#d95319'); ink = hex2rgb('#333333'); grey = hex2rgb('#b9c2ce'); green = hex2rgb('#4d7a3a');
keepg = [2 3 4]; if numel(groups) >= 5, keepg = [2 3 4 5]; end
cols = {green, navy, orange, hex2rgb('#f0b79c')}; R = S.uk_after_ecb(strcmp({S.uk_after_ecb.ecb}, es));
ser = {'break-even, 3 years', 'break-even, 5 years', 'break-even, 10 years', 'forward inflation, 5 years', 'real yield, 5 years', 'nominal yield, 5 years'}; ng = numel(keepg);
ax = axes('Parent', f, 'Position', [0.06 0.16 0.92 0.62]); hold(ax, 'on'); hh = zeros(1, ng);
for i = 1:numel(ser)
    for q = 1:ng
        r = R(strcmp({R.series}, ser{i}) & strcmp({R.group}, groups{keepg(q)})); x = i + (q - (ng + 1) / 2) * 0.17;
        plot(ax, [x x], r.b(2) + 1.96 * r.se(2) * [-1 1], '-', 'Color', cols{q}, 'LineWidth', 1.5); hh(q) = plot(ax, x, r.b(2), 'o', 'Color', cols{q}, 'MarkerFaceColor', cols{q}, 'MarkerSize', 5);
    end
end
plot(ax, [0.4 numel(ser) + 0.6], [0 0], '-', 'Color', grey);
set(ax, 'XLim', [0.4 numel(ser) + 0.6], 'XTick', 1:numel(ser), 'XTickLabel', ser, 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
tk = strsplit(es, ':'); ylabel(ax, sprintf('bp per bp of the ECB surprise (%s)', strrep(tk{2}, '_', ' ')), 'FontSize', 9, 'Color', ink);
legend(ax, hh, strtrim(groups(keepg)), 'Location', 'northwest', 'Box', 'off', 'FontSize', 8);
title(ax, sprintf('Two-day change of UK implied inflation and yields on the ECB surprise, ECB decision days %s (95%% intervals)', ptxt), 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
annotation(f, 'textbox', [0.01 0.89 0.98 0.09], 'String', 'UK implied inflation after ECB announcements, by who spoke first', 'EdgeColor', 'none', 'FontSize', 12, 'FontWeight', 'bold', 'Color', navy, 'Interpreter', 'none');
try, set(ax, 'GridColor', grey); catch, end
end
