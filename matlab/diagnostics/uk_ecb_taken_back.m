function S = uk_ecb_taken_back(opt)
% UK_ECB_TAKEN_BACK  How much of each Bank of England window surprise is still
% there at the close? Every surprise of the UK-MPD with a daily counterpart, on
% the days shared with the ECB, after an ECB decision earlier in the month and in
% the baseline (neither).
%
%   S = uk_ecb_taken_back(opt), with the fields of OPT (defaults in brackets)
%   first_year, last_year   MPC announcements used [1997, 2019]
%   exclude      dates left out of the shared days [{'2008-11-06'}]
%   horizons     trading days after the announcement at which the daily series
%                is read; 0 is the close of the day [[0 1 5]]
%   min_events   smallest number of announcements for a slope to be shown [15]
%   make_figure [true], show_figure [true], save_table [true]
%
% For each series the change from the close before the announcement to the close
% of the day (and later closes) is regressed on the change of the same series in
% the window. A slope of one means the window move is still in the price and the
% rest of the day is unrelated to it; a slope below one means part of it is taken
% back, above one that it is extended. "Taken back" is one minus the slope.
%
% The daily counterparts:
%   short-sterling futures 1-4   forward rates of the Bank of England bank
%                                liability curve at 3, 6, 9 and 12 months. That
%                                curve is read before the noon announcement (its
%                                value on the day does not move with the window:
%                                the slope is zero in every group), so for these
%                                four series "the close" is the reading of the
%                                next day and every horizon is one day later.
%   gilts 1, 2, 5 and 10 years   Bank of England nominal spot curve
%   stock indices, sterling      data/licensed/lseg_daily.csv (skipped without it)
% The curve rates are fitted, not the traded contract, so the slope need not be
% exactly one even when nothing is taken back: read the shared days against the
% baseline, not against one. The window OIS rates of the UK-MPD have too few
% announcements on shared days to be compared and are left out.
%
%   S   .rows : struct array with the series, group, horizon, n, slope, standard
%               error, and for the shared days the difference from the baseline
% Output: results/figures/uk_ecb_taken_back.png and results/output/uk_ecb_taken_back.csv.
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('first_year', 1997, 'last_year', 2019, 'exclude', {{'2008-11-06'}}, 'horizons', [0 1 5], 'min_events', 15, 'make_figure', true, 'show_figure', true, 'save_table', true));
E = uk_mpd(P); dd = E.dd(:); dv = datevec(dd); y = dv(:, 1); mpc = E.isMPC(:);
xl = fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'); Ae = read_mpd_sheet(xl, 'Monetary Event Window', 'date'); ed = sort(Ae.dn(:)); ev = datevec(ed); sh = ismember(dd, ed);
eym = 100 * ev(:, 1) + ev(:, 2); uym = 100 * y + dv(:, 2); earlier = arrayfun(@(i) any(eym == uym(i) & ed < dd(i)), (1:numel(dd))');
ex = opt.exclude; if ischar(ex), ex = {ex}; end
keep = true(size(dd)); if ~isempty(ex), keep = ~ismember(dd, cellfun(@(s) datenum(s, 'yyyy-mm-dd'), ex)); end
g = mpc & dd < datenum(2099, 1, 1) & y >= opt.first_year & y <= opt.last_year;
G = {'shared with the ECB', sh & keep; 'ECB earlier in the month', ~sh & earlier; 'baseline', ~sh & ~earlier}; nG = size(G, 1); H = opt.horizons(:)'; nH = numel(H);
ptxt = sprintf('%d-%d', opt.first_year, opt.last_year); if isempty(ex), xt = ''; else, xt = sprintf('; shared days without %s', strjoin(ex, ', ')); end

Ts = read_table_csv(fullfile(P.data, 'derived', 'uk_yc_short_daily.csv')); Tr = read_table_csv(fullfile(P.data, 'derived', 'uk_yc_real_daily.csv'));
%     name                     window column  scale  daily table  daily column      scale  logs   days later
D = {'future 1 (next day)',    'FSScm1',      100,   Ts,          'bf0.25',         100,   false, 1;
     'future 2 (next day)',    'FSScm2',      100,   Ts,          'bf0.5',          100,   false, 1;
     'future 3 (next day)',    'FSScm3',      100,   Ts,          'bf0.75',         100,   false, 1;
     'future 4 (next day)',    'FSScm4',      100,   Ts,          'bf1.0',          100,   false, 1;
     'gilt 1 year',            'GB1YT=RR',    100,   Ts,          'gs1.0',          100,   false, 0;
     'gilt 2 years',           'GB2YT=RR',    100,   Tr,          'ns2',            100,   false, 0;
     'gilt 5 years',           'GB5YT=RR',    100,   Tr,          'ns5',            100,   false, 0;
     'gilt 10 years',          'GB10YT=RR',   100,   Tr,          'ns10',           100,   false, 0};
fl = fullfile(P.licensed, 'lseg_daily.csv');
if exist(fl, 'file')
    L = read_table_csv(fl);
    D = [D; {'FTSE All-Share', '.FTAS', 1, L, '.FTAS|TRDPRC_1', 100, true, 0; 'FTSE 100', '.FTSE', 1, L, '.FTSE|TRDPRC_1', 100, true, 0; 'FTSE 250', '.FTMC', 1, L, '.FTMC|TRDPRC_1', 100, true, 0; ...
             'dollar per pound', 'GBP=', 1, L, 'GBP=|BID', 100, true, 0; 'euro per pound', 'EURGBP=', -1, L, 'EURGBP=|BID', -100, true, 0}];
else
    fprintf('data/licensed/lseg_daily.csv not found: stock indices and sterling are skipped\n');
end

fprintf('\nHow much of the window surprise is in the price at later closes? MPC announcements %s%s\n', ptxt, xt);
fprintf('Slope of the change since the close before the announcement on the change in the window (robust standard errors); taken back = 1 - slope at the close\n');
fprintf('Futures: the daily curve is read before noon, so each horizon is one day later ("close" = the reading of the next day)\n');
hs = arrayfun(@(h) sprintf('%-14s', iff(h == 0, 'close', sprintf('+%d days', h))), H, 'UniformOutput', false);
fprintf('   %-22s %-26s %4s | %s| %10s | %s\n', 'series', 'group', 'n', [hs{:}], 'taken back', 'shared less baseline at the close');
S.rows = struct('series', {}, 'group', {}, 'n', {}, 'slope', {}, 'se', {}, 'taken_back', {}, 'diff', {}, 'diff_se', {}, 'window_sd', {});
for i = 1:size(D, 1)
    w = D{i, 3} * E.col(D{i, 2}); w = w(:); [k, v] = tseries(D{i, 4}, D{i, 5}); M = after(k, v, dd, D{i, 6}, H + D{i, 8}, D{i, 7}); ok = g & isfinite(w) & all(isfinite(M), 2);
    ks = ok & G{1, 2}; kb = ok & G{3, 2}; df = NaN; ds = NaN;
    if sum(ks) >= opt.min_events && sum(kb) >= opt.min_events
        kk = ks | kb; s = double(G{1, 2}(kk)); [b, se] = ols_hc(M(kk, 1), [ones(sum(kk), 1), s, w(kk), s .* w(kk)]); df = b(4); ds = se(4);
    end
    for q = 1:nG
        kq = ok & G{q, 2}; if sum(kq) < opt.min_events, fprintf('   %-22s %-26s %4d | too few\n', D{i, 1}, G{q, 1}, sum(kq)); continue; end
        b = nan(1, nH); se = b; for h = 1:nH, [bb, ss] = ols_hc(M(kq, h), [ones(sum(kq), 1), w(kq)]); b(h) = bb(2); se(h) = ss(2); end
        r = struct('series', D{i, 1}, 'group', G{q, 1}, 'n', sum(kq), 'slope', b, 'se', se, 'taken_back', 1 - b(1), 'diff', NaN, 'diff_se', NaN, 'window_sd', std(w(kq)));
        txt = ''; if q == 1 && isfinite(df), r.diff = df; r.diff_se = ds; txt = sprintf('%+.2f (%.2f), t = %+.1f', df, ds, df / ds); end
        S.rows(end + 1) = r; cs = arrayfun(@(h) sprintf('%+5.2f (%.2f)  ', b(h), se(h)), 1:nH, 'UniformOutput', false);
        fprintf('   %-22s %-26s %4d | %s| %9.0f%% | %s\n', D{i, 1}, G{q, 1}, sum(kq), [cs{:}], 100 * r.taken_back, txt);
    end
end
S.horizons = H; S.groups = G(:, 1)';

if opt.save_table
    f = fullfile(P.output, 'uk_ecb_taken_back.csv'); fid = fopen(f, 'w'); fprintf(fid, 'series,group,n,window_sd');
    for h = H, fprintf(fid, ',slope_%dd,se_%dd', h, h); end, fprintf(fid, ',taken_back_at_close,shared_less_baseline,shared_less_baseline_se\n');
    for r = S.rows
        fprintf(fid, '%s,%s,%d,%.4f', r.series, r.group, r.n, r.window_sd); for h = 1:nH, fprintf(fid, ',%.4f,%.4f', r.slope(h), r.se(h)); end
        fprintf(fid, ',%.4f,%s,%s\n', r.taken_back, num2str(r.diff, '%.4f'), num2str(r.diff_se, '%.4f'));
    end
    fclose(fid); fprintf('wrote %s\n', f);
end
if opt.make_figure
    Wd = 10.5; Hh = 4.8; f = figure('visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0 0 Wd Hh], 'PaperUnits', 'inches', 'PaperPosition', [0 0 Wd Hh], 'PaperSize', [Wd Hh]);
    draw(f, S, ptxt); out = fullfile(P.figures, 'uk_ecb_taken_back.png'); print(f, out, '-dpng', '-r130'); close(f); fprintf('saved %s\n', out);
end
if opt.show_figure
    f = figure('Color', 'w', 'Name', 'How much of the window surprise is in the close?', 'NumberTitle', 'off', 'Units', 'normalized', 'OuterPosition', [0.08 0.2 0.84 0.6]); draw(f, S, ptxt); drawnow;
end
end

function v = iff(c, a, b)
if c, v = a; else, v = b; end
end

function M = after(k, v, dates, sc, H, logs)
% change from the close before each date to the close H trading days after it
ok = isfinite(k) & isfinite(v); k = k(ok); v = v(ok); [k, o] = sort(k); v = v(o); if logs, v = log(v); end
M = nan(numel(dates), numel(H)); [tf, j] = ismember(dates, k);
for i = find(tf(:) & j(:) > 1 & j(:) + max(H) <= numel(k))'
    if k(j(i)) - k(j(i) - 1) <= 5, M(i, :) = sc * (v(j(i) + H) - v(j(i) - 1))'; end
end
end

function draw(f, S, ptxt)
navy = hex2rgb('#17365d'); orange = hex2rgb('#d95319'); ink = hex2rgb('#333333'); grey = hex2rgb('#b9c2ce'); cols = {orange, navy}; gr = {S.groups{1}, S.groups{3}};
names = unique({S.rows.series}, 'stable'); names = names(cellfun(@isempty, strfind(names, 'FTSE'))); n = numel(names);   % stock indices: intervals too wide to draw
ax = axes('Parent', f, 'Position', [0.07 0.2 0.9 0.6]); hold(ax, 'on');
plot(ax, [0.4 n + 0.6], [1 1], '--', 'Color', grey, 'LineWidth', 1); plot(ax, [0.4 n + 0.6], [0 0], '-', 'Color', grey);
for i = 1:n
    for q = 1:2
        j = find(strcmp({S.rows.series}, names{i}) & strcmp({S.rows.group}, gr{q})); if isempty(j), continue; end
        b = S.rows(j).slope(1); se = S.rows(j).se(1); x = i + (q - 1.5) * 0.3;
        plot(ax, [x x], b + 1.96 * se * [-1 1], '-', 'Color', cols{q}, 'LineWidth', 1.4); plot(ax, x, b, 'o', 'Color', cols{q}, 'MarkerFaceColor', cols{q}, 'MarkerSize', 5);
    end
end
lab = strrep(strrep(strrep(names, ' (next day)', '*'), ' per pound', '/GBP'), 'future', 'fut.');
set(ax, 'XLim', [0.4 n + 0.6], 'YLim', [-0.5 2], 'XTick', 1:n, 'XTickLabel', lab, 'FontSize', 8, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
try, set(ax, 'GridColor', grey); catch, end
ylabel(ax, 'change over the day per unit of the window change', 'FontSize', 9, 'Color', ink);
xlabel(ax, '* short-sterling futures: daily curve read the next day', 'FontSize', 8, 'Color', ink);
lg = {'days shared with the ECB', 'baseline: no ECB decision that day or earlier in the month'};   % key drawn by hand: the same in MATLAB and Octave
for q = 1:2
    plot(ax, 0.62 + (q - 1) * 0.24 * n, -0.3, 'o', 'Color', cols{q}, 'MarkerFaceColor', cols{q}, 'MarkerSize', 5); text(0.62 + (q - 1) * 0.24 * n + 0.1, -0.3, lg{q}, 'Parent', ax, 'FontSize', 8, 'Color', ink, 'VerticalAlignment', 'middle');
end
annotation(f, 'textbox', [0.01 0.89 0.98 0.09], 'String', sprintf('How much of the Bank of England window surprise is in the price at the close? MPC announcements %s (95%% intervals)', ptxt), ...
    'EdgeColor', 'none', 'FontSize', 11, 'FontWeight', 'bold', 'Color', navy, 'Interpreter', 'none');
end
