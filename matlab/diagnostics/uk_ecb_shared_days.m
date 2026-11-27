function out = uk_ecb_shared_days(opt)
% UK_ECB_SHARED_DAYS  What is different on the days when the Bank of England and
% the ECB both decide: are the two surprises correlated, and does sterling then
% fail to move against the euro?
%
% From 1999 to 2014 the MPC and the ECB Governing Council usually met on the
% same Thursday: the MPC announced at 12:00 UK time, the ECB 45 minutes later,
% with its press conference at 13:30 UK time. The UK-MPD window around the MPC
% announcement ends before the ECB speaks.
%
%   out = uk_ecb_shared_days(opt), with the fields of OPT (defaults in brackets)
%   events       'decisions': MPC announcements; 'all': also press conferences ['decisions']
%   first_year, last_year  sample [1999, 2019] (the ECB decides from January 1999)
%   ecb_rates    euro-area surprises (EA-MPD, basis points) compared with the UK ones
%                [{'OIS_1M', 'OIS_3M', 'OIS_1Y', 'OIS_2Y'}]
%   ecb_window   'release' (the decision), 'conference', or 'event' (both) ['event']
%   drop_dates   dates left out of every test, e.g. {'2008-11-06'} [{}]
%   horizons     trading days for the daily responses of sterling [0 1 5 10 20]
%   make_figure [true], show_figure [false], save_table [true]
%
% Four tests, printed and stored in OUT:
%   1. correlation of the UK and the euro-area surprises on the shared days;
%   2. the same with the UK decisions that are not on an ECB day, paired with
%      the ECB decision of the same month: if the surprises are correlated
%      there too, the two banks respond to common news whatever the day;
%   3. sterling in the window of the MPC announcement, against the euro and
%      against the dollar, per unit of the target factor: shared days against
%      the others;
%   4. sterling against the euro over the whole day and the following days, and
%      on the shared days its split into the move in the MPC window, the move
%      in the ECB window and the rest of the day.
% Test 4 needs data/licensed/lseg_daily.csv; it is skipped if the file is absent.
% A group with fewer than 10 events is not estimated.
%
% The shared days are almost all in 1999-2014 and the other days are spread over
% the whole sample, so a difference between the two groups can be a difference
% between periods. last_year = 2007 keeps the years in which both kinds of day
% are about equally frequent and the crisis is out.
%
% Output: results/output/uk_ecb_shared_days.csv, results/figures/uk_ecb_shared_days.png.
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('events', 'decisions', 'first_year', 1999, 'last_year', 2019, 'ecb_rates', {{'OIS_1M', 'OIS_3M', 'OIS_1Y', 'OIS_2Y'}}, ...
    'ecb_window', 'event', 'drop_dates', {{}}, 'horizons', [0 1 5 10 20], 'make_figure', true, 'show_figure', false, 'save_table', true));
if ~any(strcmp(opt.events, {'decisions', 'all'})), error('uk_ecb_shared_days:events', 'events must be ''decisions'' or ''all'''); end
sheets = struct('release', 'Press Release Window', 'conference', 'Press Conference Window', 'event', 'Monetary Event Window');
if ~isfield(sheets, opt.ecb_window), error('uk_ecb_shared_days:window', 'ecb_window must be ''release'', ''conference'' or ''event'''); end
dropd = opt.drop_dates; if ischar(dropd), dropd = {dropd}; end
dropn = zeros(1, numel(dropd)); for i = 1:numel(dropd), dropn(i) = datenum(dropd{i}, 'yyyy-mm-dd'); end
rows = {};                                       % lines of the csv table: test, sample, series, n, estimate, t
MINN = 10;                                       % smallest group for which a regression is run

% ---- events ----
E = uk_mpd(P); dd = E.dd(:); use = isfinite(E.T(:)) & dd >= datenum(opt.first_year, 1, 1) & dd <= datenum(opt.last_year, 12, 31) & ~ismember(dd, dropn);
if strcmp(opt.events, 'decisions'), use = use & E.isMPC(:); end
d = dd(use); ne = numel(d);
bp = @(nm) 100 * pick(E.col(nm), use);           % rate surprises in basis points
f1 = bp('FSScm1'); f1(~isfinite(f1)) = 0;
tg = pick(E.T(:), use); tg = tg * std(f1) / std(tg) * sign(corr1(tg, f1));      % target factor in basis points of the front short-sterling future
pa = pick(E.P(:), use); g2 = bp('GB2YT=RR'); ok = isfinite(g2); pa = pa / std(pa) * sign(corr1(pa(ok), g2(ok)));   % path factor, one standard deviation
sgbp = pick(E.col('GBP='), use);                 % sterling in the MPC window, % (up = sterling appreciates): against the dollar
seur = -pick(E.col('EURGBP='), use);             %   and against the euro
A = read_mpd_sheet(fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'), sheets.(opt.ecb_window), 'date');
Aev = read_mpd_sheet(fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'), sheets.event, 'date');
ad = A.dn(:); [sh, ia] = ismember(d, ad);        % sh: the UK event is on the day of an ECB decision
[yy, mo] = ymd(d); [ay, am] = ymd(ad);
fprintf('UK-MPD %s, %d-%d: %d, of which %d on the day of an ECB decision\n', strrep(strrep(opt.events, 'decisions', 'MPC announcements'), 'all', 'events'), opt.first_year, opt.last_year, ne, sum(sh));
if ~isempty(dropd), fprintf('left out: %s\n', strjoin(dropd, ', ')); end
% the ECB decision of the same month, for the UK events that are not on an ECB day
im = zeros(ne, 1); gap = nan(ne, 1);
for i = find(~sh)'
    j = find(ay == yy(i) & am == mo(i)); if isempty(j), continue; end
    [~, q] = min(abs(ad(j) - d(i))); im(i) = j(q); gap(i) = ad(j(q)) - d(i);
end
pl = ~sh & im > 0;
fprintf('UK %s not on an ECB day with an ECB decision in the same month: %d (the ECB decision is %.0f days away at the median)\n\n', ...
        strrep(strrep(opt.events, 'decisions', 'announcements'), 'all', 'events'), sum(pl), median(abs(gap(pl))));

% ---- 1 and 2. correlation of the surprises ----
UK = {'target factor', tg; 'path factor', pa; 'front short-sterling future', f1; '2-year gilt', g2};
nr = numel(opt.ecb_rates); C1 = nan(size(UK, 1), nr, 5); C2 = C1;
for b = 1:2
    if b == 1, g = sh; idx = ia; fprintf('1. Shared days: the UK surprise and the ECB surprise of the same day (ECB window: %s)\n', opt.ecb_window);
    else, g = pl; idx = im; fprintf('2. Other days: the UK surprise and the ECB surprise of the same month\n'); end
    fprintf('   %-28s %-8s %5s %12s %10s %18s %12s\n', 'UK surprise', 'ECB', 'n', 'correlation', 'rank corr.', 'slope (robust t)', 'same sign');
    for u = 1:size(UK, 1)
        for r = 1:nr
            x = UK{u, 2}; e = nan(ne, 1); v = A.v(opt.ecb_rates{r}); e(g) = v(idx(g)); k = g & isfinite(x) & isfinite(e);
            if sum(k) < 10, continue; end
            [bs, ts] = slope(e(k), x(k)); nz = k & x ~= 0 & e ~= 0; st = [sum(k), corr1(x(k), e(k)), corr1(rnk(x(k)), rnk(e(k))), bs, ts, mean(sign(x(nz)) == sign(e(nz)))];
            fprintf('   %-28s %-8s %5d %+12.2f %+10.2f %+10.2f (%4.1f) %11.0f%%\n', UK{u, 1}, opt.ecb_rates{r}, st(1), st(2), st(3), st(4), st(5), 100 * st(6));
            if b == 1, C1(u, r, :) = st(1:5); else, C2(u, r, :) = st(1:5); end
            rows(end + 1, :) = {sprintf('%d. correlation of surprises', b), ifelse(b == 1, 'shared days', 'other days, ECB decision of the month'), [UK{u, 1} ' and ' opt.ecb_rates{r}], st(1), st(2), st(5)}; %#ok<AGROW>
        end
    end
    fprintf('\n');
end
out.corr_shared = C1; out.corr_other = C2; out.uk_series = UK(:, 1)'; out.ecb_rates = opt.ecb_rates;

% ---- 3. sterling in the window of the MPC announcement ----
fprintf('3. Sterling in the window of the MPC announcement, %% per 10 basis points of the target factor (robust t)\n');
fprintf('   %-22s %22s %22s %16s\n', '', 'no ECB that day', 'ECB the same day', 't of difference');
Y3 = {'against the euro', seur; 'against the dollar', sgbp; 'euro less dollar leg', seur - sgbp}; W3 = nan(3, 5);
for q = 1:3
    y = Y3{q, 2}; bb = nan(1, 2); vv = nan(1, 2); nn = zeros(1, 2); txt = {'', ''};
    for gI = 1:2
        k = isfinite(y) & (sh == (gI == 2)); nn(gI) = sum(k);
        if nn(gI) < MINN, txt{gI} = sprintf('%22s', 'too few'); continue; end
        [b, V] = ols_rob(y(k), [ones(nn(gI), 1), tg(k) / 10, pa(k)]); bb(gI) = b(2); vv(gI) = V(2, 2); txt{gI} = sprintf('%+12.3f (%5.1f)   ', b(2), b(2) / sqrt(V(2, 2)));
        rows(end + 1, :) = {'3. sterling in the MPC window', ifelse(gI == 1, 'no ECB that day', 'ECB the same day'), Y3{q, 1}, nn(gI), b(2), b(2) / sqrt(V(2, 2))}; %#ok<AGROW>
    end
    td = (bb(1) - bb(2)) / sqrt(vv(1) + vv(2)); W3(q, :) = [bb(1), bb(1) / sqrt(vv(1)), bb(2), bb(2) / sqrt(vv(2)), td];
    fprintf('   %-22s %s %s %12.1f     n = %d and %d\n', Y3{q, 1}, txt{1}, txt{2}, td, nn(1), nn(2));
end
fprintf('   (one regression per group, on the target and the path factor)\n\n');
out.window = W3;

% ---- 4. sterling against the euro over the day and after ----
file = fullfile(P.licensed, 'lseg_daily.csv');
if ~exist(file, 'file')
    fprintf('4. skipped: data/licensed/lseg_daily.csv is not there\n');
else
    L = read_table_csv(file); [ke, ve] = tseries(L, 'EURGBP=|BID'); [ku, vu] = tseries(L, 'GBP=|BID');
    [ke, ye] = clean(ke, -100 * log(ve)); [ku, yu] = clean(ku, 100 * log(vu)); hs = opt.horizons(:)';
    fprintf('4. Sterling from the close of the day before, %% per 10 basis points of the target factor (robust t)\n');
    hl = arrayfun(@(h) sprintf('day %d', h), hs, 'UniformOutput', false);
    fprintf('   %-26s %-18s', '', 'group'); fprintf(' %15s', hl{:}); fprintf('\n');
    S4 = {'against the euro', ke, ye; 'against the dollar', ku, yu}; D4 = nan(2, 2, numel(hs), 2);
    for q = 1:2
        kk = S4{q, 2}; yv = S4{q, 3}; [tf, j0] = ismember(d, kk);
        for gI = 1:2
            fprintf('   %-26s %-18s', S4{q, 1}, ifelse(gI == 1, 'no ECB that day', 'ECB the same day'));
            for c = 1:numel(hs)
                h = hs(c); k = tf & j0 > 1 & j0 + h <= numel(yv) & (sh == (gI == 2)); jj = j0(k);
                if sum(k) < MINN, fprintf(' %15s', 'too few'); continue; end
                [b, V] = ols_rob(yv(jj + h) - yv(jj - 1), [ones(sum(k), 1), tg(k) / 10, pa(k)]);
                D4(q, gI, c, :) = [b(2), b(2) / sqrt(V(2, 2))]; fprintf(' %+8.2f (%4.1f)', b(2), b(2) / sqrt(V(2, 2)));
                rows(end + 1, :) = {sprintf('4. sterling %s, day %d', S4{q, 1}, h), ifelse(gI == 1, 'no ECB that day', 'ECB the same day'), 'target factor, 10 bp', sum(k), b(2), b(2) / sqrt(V(2, 2))}; %#ok<AGROW>
            end
            fprintf('\n');
        end
    end
    out.daily = D4; out.horizons = hs;
    % the shared days: the day's move of sterling against the euro, split into the two windows and the rest
    [tf, j0] = ismember(d, ke); k = sh & tf & j0 > 1 & isfinite(seur); ew = nan(ne, 1); v = -Aev.v('EURGBP'); [~, ie] = ismember(d, Aev.dn(:)); ew(sh) = v(ie(sh)); k = k & isfinite(ew);
    day = nan(ne, 1); day(k) = ye(j0(k)) - ye(j0(k) - 1); parts = {'the whole day', day; 'MPC window', seur; 'ECB window (decision and press conference)', ew; 'rest of the day', day - seur - ew};
    fprintf('\n   Shared days (%d): sterling against the euro, %% per 10 basis points of the target factor\n', sum(k)); S5 = nan(4, 2);
    if sum(k) < MINN, fprintf('   too few shared days for the split\n'); end
    for q = 1:4 * (sum(k) >= MINN)
        [b, V] = ols_rob(parts{q, 2}(k), [ones(sum(k), 1), tg(k) / 10, pa(k)]); S5(q, :) = [b(2), b(2) / sqrt(V(2, 2))];
        fprintf('   %-44s %+8.3f (%4.1f)\n', parts{q, 1}, S5(q, 1), S5(q, 2));
        rows(end + 1, :) = {'4. shared days, sterling against the euro', parts{q, 1}, 'target factor, 10 bp', sum(k), S5(q, 1), S5(q, 2)}; %#ok<AGROW>
    end
    % the same split with the ECB surprise next to the UK one
    e3 = nan(ne, 1); v = Aev.v('OIS_3M'); e3(sh) = v(ie(sh)); k2 = k & isfinite(e3);
    if sum(k2) >= 2 * MINN
        [b, V] = ols_rob(day(k2), [ones(sum(k2), 1), tg(k2) / 10, e3(k2) / 10, pa(k2)]);
        fprintf('   the whole day, on the UK target factor and the ECB surprise (3-month OIS), each per 10 basis points: %+.3f (%.1f) and %+.3f (%.1f), n = %d\n', ...
                b(2), b(2) / sqrt(V(2, 2)), b(3), b(3) / sqrt(V(3, 3)), sum(k2));
        rows(end + 1, :) = {'4. shared days, sterling against the euro', 'the whole day, with the ECB surprise', 'target factor, 10 bp', sum(k2), b(2), b(2) / sqrt(V(2, 2))}; %#ok<AGROW>
        rows(end + 1, :) = {'4. shared days, sterling against the euro', 'the whole day, with the ECB surprise', 'ECB 3-month OIS, 10 bp', sum(k2), b(3), b(3) / sqrt(V(3, 3))}; %#ok<AGROW>
    end
    out.split = S5; fprintf('\n');
end

% ---- output ----
out.dates = d; out.shared = sh; out.target = tg; out.path = pa; out.table = rows;
if opt.save_table
    file = fullfile(P.output, 'uk_ecb_shared_days.csv'); fid = fopen(file, 'w'); fprintf(fid, 'test,sample,series,n,estimate,t\n');
    for i = 1:size(rows, 1), fprintf(fid, '"%s","%s","%s",%d,%.5f,%.3f\n', rows{i, :}); end
    fclose(fid); fprintf('saved %s\n', file);
end
if opt.make_figure || opt.show_figure
    r = find(strcmp(opt.ecb_rates, 'OIS_3M'), 1); if isempty(r), r = 1; end
    v = A.v(opt.ecb_rates{r}); e1 = nan(ne, 1); e1(sh) = v(ia(sh)); e2 = nan(ne, 1); e2(pl) = v(im(pl));
    ttl = sprintf('Bank of England and ECB surprises, %d-%d', opt.first_year, opt.last_year);
    if opt.make_figure
        f = figure('visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0 0 11 5], 'PaperUnits', 'inches', 'PaperPosition', [0 0 11 5], 'PaperSize', [11 5]);
        scatter2(f, tg, e1, e2, sh, pl, opt.ecb_rates{r}, ttl); outfile = fullfile(P.figures, 'uk_ecb_shared_days.png');
        print(f, outfile, '-dpng', '-r130'); close(f); fprintf('saved %s\n', outfile);
    end
    if opt.show_figure
        f = figure('Color', 'w', 'Name', ttl, 'NumberTitle', 'off'); scatter2(f, tg, e1, e2, sh, pl, opt.ecb_rates{r}, ttl); drawnow;
    end
end
end

% ------------------------------------------------------------------------------
function v = pick(x, use), x = x(:); v = x(use); end

function r = ifelse(c, a, b), if c, r = a; else, r = b; end, end

function [y, m] = ymd(dn), V = datevec(dn); y = V(:, 1); m = V(:, 2); end

function [k, y] = clean(k, y), g = isfinite(y) & isfinite(k); k = k(g); y = y(g); [k, o] = sort(k); y = y(o); end

function [b, V] = ols_rob(y, X)
% least squares with heteroskedasticity-robust covariance
b = X \ y; e = y - X * b; V = (X' * X) \ ((X .* e)' * (X .* e)) / (X' * X);
end

function [b, t] = slope(y, x)
[c, V] = ols_rob(y, [ones(numel(x), 1), x]); b = c(2); t = c(2) / sqrt(V(2, 2));
end

function r = rnk(x)
% ranks, with the average rank for ties
[s, o] = sort(x(:)); n = numel(s); r = zeros(n, 1); i = 1;
while i <= n
    j = i; while j < n && s(j + 1) == s(i), j = j + 1; end
    r(o(i:j)) = (i + j) / 2; i = j + 1;
end
end

function scatter2(f, tg, e1, e2, sh, pl, ename, ttl)
ink = hex2rgb('#333333'); c = hex2rgb('#17365d'); lab = {'ECB decision the same day', 'ECB decision in the same month, another day'}; X = {tg(sh), tg(pl)}; Y = {e1(sh), e2(pl)};
lim = 0; for q = 1:2, k = isfinite(X{q}) & isfinite(Y{q}); lim = max([lim; abs(X{q}(k)); abs(Y{q}(k))]); end
lim = 1.05 * lim;
for q = 1:2
    ax = axes('Parent', f, 'Position', [0.08 + (q - 1) * 0.49, 0.14, 0.4, 0.7]); hold(ax, 'on'); k = isfinite(X{q}) & isfinite(Y{q}); x = X{q}(k); y = Y{q}(k);
    plot(ax, [-lim lim], [0 0], '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 0.5); plot(ax, [0 0], [-lim lim], '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 0.5);
    plot(ax, x, y, 'o', 'Color', c, 'MarkerSize', 4);
    if numel(x) > 2, b = [ones(numel(x), 1), x] \ y; plot(ax, [-lim lim], b(1) + b(2) * [-lim lim], '-', 'Color', c, 'LineWidth', 1.4); end
    set(ax, 'XLim', [-lim lim], 'YLim', [-lim lim], 'Box', 'off', 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, 'TickDir', 'out');
    xlabel(ax, 'UK target factor, basis points', 'Color', ink, 'FontSize', 9); if q == 1, ylabel(ax, sprintf('ECB surprise, %s, basis points', strrep(ename, '_', ' ')), 'Color', ink, 'FontSize', 9); end
    text(0, 1.04, sprintf('%s (n = %d, correlation %+.2f)', lab{q}, numel(x), corr1(x, y)), 'Parent', ax, 'Units', 'normalized', 'FontSize', 9.5, 'Color', ink, 'VerticalAlignment', 'bottom', 'Interpreter', 'none');
end
annotation(f, 'textbox', [0.005 0.92 0.99 0.07], 'String', ttl, 'EdgeColor', 'none', 'FontSize', 12, 'Color', c, 'FontWeight', 'bold', 'Interpreter', 'none');
end
