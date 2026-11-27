function S = uk_ecb_muted(opt)
% UK_ECB_MUTED  Do UK financial markets hold back on the days shared with the ECB,
% waiting for its decision at 12:45 London? Three checks on the MPC announcements.
%
%   S = uk_ecb_muted(opt), with the fields of OPT (defaults in brackets)
%   first_year, last_year   MPC announcements used [1999, 2014]
%   exclude      dates left out of the shared days [{'2008-11-06'}]
%   ecb_surprise EA-MPD measure of the ECB surprise in check C, 'window:column'
%                ['event:DE2Y']
%   make_figure [true], show_figure [true], save_table [true]
%
% The regressor is the window change of the front short-sterling future, in
% basis points (per 10 bp for stock prices and exchange rates).
% A. In the BoE window: response of the other futures, the gilt yields, stock
%    prices and sterling, on shared days and on other days, with the difference.
%    A muted response is a smaller slope on shared days.
% B. After the window: the change from the close before to the close of the day,
%    and the further change by the next close. Markets that wait show less at the
%    close and more afterwards on shared days. Gilts and the sterling index are
%    public; stock prices and the two exchange rates need
%    data/licensed/lseg_daily.csv and are skipped without it.
% C. The ECB's own news: on shared days, the one-day change on the BoE surprise
%    and on the ECB surprise together; and on the ECB days without an MPC
%    announcement, on the ECB surprise.
%
%   S   .window, .after, .ecb (structs with the slopes, standard errors and tests)
% Output: results/figures/uk_ecb_muted.png and results/output/uk_ecb_muted.csv.
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('first_year', 1999, 'last_year', 2014, 'exclude', {{'2008-11-06'}}, 'ecb_surprise', 'event:DE2Y', 'make_figure', true, 'show_figure', true, 'save_table', true));
E = uk_mpd(P); dd = E.dd(:); dv = datevec(dd); y = dv(:, 1); mpc = E.isMPC(:) & dd < datenum(2099, 1, 1);
wsheet = struct('release', 'Press Release Window', 'conference', 'Press Conference Window', 'event', 'Monetary Event Window');
tk = strsplit(opt.ecb_surprise, ':'); if numel(tk) ~= 2 || ~isfield(wsheet, tk{1}), error('uk_ecb_muted:ecb', 'ecb_surprise: write ''window:column'''); end
xl = fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'); Ae = read_mpd_sheet(xl, 'Monetary Event Window', 'date'); ed = sort(Ae.dn(:)); sh = ismember(dd, ed);
Am = read_mpd_sheet(xl, wsheet.(tk{1}), 'date'); vm = Am.v(tk{2}); vm = vm(:);
ex = opt.exclude; if ischar(ex), ex = {ex}; end
keep = true(size(dd)); if ~isempty(ex), keep = ~ismember(dd, cellfun(@(s) datenum(s, 'yyyy-mm-dd'), ex)); end
f1 = 100 * E.col('FSScm1'); f1 = f1(:); g = mpc & y >= opt.first_year & y <= opt.last_year & isfinite(f1); S1 = g & sh & keep; O1 = g & ~sh;
ptxt = sprintf('%d-%d', opt.first_year, opt.last_year);

% ---- A. in the window ----
W = {'future 2 (bp)', 100 * E.col('FSScm2'), 1; 'future 4 (bp)', 100 * E.col('FSScm4'), 1; 'gilt 1y (bp)', 100 * E.col('GB1YT=RR'), 1; 'gilt 2y (bp)', 100 * E.col('GB2YT=RR'), 1; ...
     'gilt 5y (bp)', 100 * E.col('GB5YT=RR'), 1; 'gilt 10y (bp)', 100 * E.col('GB10YT=RR'), 1; 'FTSE All-Share (%)', E.col('.FTAS'), 10; 'FTSE 250 (%)', E.col('.FTMC'), 10; ...
     'dollar per pound (%)', E.col('GBP='), 10; 'euro per pound (%)', -E.col('EURGBP='), 10};
fprintf('\nA. In the BoE window, MPC announcements %s (shared days %d, other days %d): response per bp of the front future (per 10 bp for stocks and sterling)\n', ptxt, sum(S1), sum(O1));
fprintf('   %-24s %16s %16s %24s\n', '', 'shared days', 'other days', 'shared minus other');
S.window = struct('name', {}, 'b', {}, 'se', {}, 'diff', {}, 'diff_se', {});
for i = 1:size(W, 1)
    [b, se, d, sd] = two_groups(W{i, 2}(:), f1 / W{i, 3}, S1, O1); S.window(end + 1) = struct('name', W{i, 1}, 'b', b, 'se', se, 'diff', d, 'diff_se', sd);
    fprintf('   %-24s %+8.2f (%.2f)  %+8.2f (%.2f)  %+8.2f (%.2f), t = %+.1f\n', W{i, 1}, b(1), se(1), b(2), se(2), d, sd, d / sd);
end

% ---- B. after the window ----
Tr = read_table_csv(fullfile(P.data, 'derived', 'uk_yc_real_daily.csv')); Ts = read_table_csv(fullfile(P.data, 'derived', 'uk_yc_short_daily.csv')); Te = read_table_csv(fullfile(P.data, 'derived', 'uk_eri_daily.csv'));
D = {'gilt 1y (bp)', Ts, 'gs1.0', 100, false, 1; 'gilt 2y (bp)', Tr, 'ns2', 100, false, 1; 'gilt 5y (bp)', Tr, 'ns5', 100, false, 1; 'gilt 10y (bp)', Tr, 'ns10', 100, false, 1; 'sterling index (%)', Te, 'eri', 100, true, 10};
fl = fullfile(P.licensed, 'lseg_daily.csv');
if exist(fl, 'file'), L = read_table_csv(fl); D = [D; {'FTSE All-Share (%)', L, '.FTAS|TRDPRC_1', 100, true, 10; 'dollar per pound (%)', L, 'GBP=|BID', 100, true, 10; 'euro per pound (%)', L, 'EURGBP=|BID', -100, true, 10}]; end
fprintf('\nB. From the close before the announcement, per bp of the front future (per 10 bp for stocks and sterling)\n');
fprintf('   %-22s | %-52s | %-52s\n   %-22s | %14s %14s %20s | %14s %14s %20s\n', '', 'at the close of the day', 'further change by the next close', '', 'shared', 'other', 'difference (t)', 'shared', 'other', 'difference (t)');
S.after = struct('name', {}, 'close', {}, 'close_se', {}, 'close_diff', {}, 'close_t', {}, 'next', {}, 'next_se', {}, 'next_diff', {}, 'next_t', {});
edv = datevec(ed); eonly = ~ismember(ed, dd(mpc)) & edv(:, 1) >= opt.first_year & edv(:, 1) <= opt.last_year;
xe = nan(numel(ed), 1); [tf, loc] = ismember(ed, Am.dn(:)); xe(tf) = vm(loc(tf)); es = nan(numel(dd), 1); [tf, loc] = ismember(dd, Am.dn(:)); es(tf) = vm(loc(tf));
S.ecb = struct('name', {}, 'boe', {}, 'boe_se', {}, 'ecb', {}, 'ecb_se', {}, 'ecb_only', {}, 'ecb_only_se', {}); C = cell(size(D, 1), 1);
for i = 1:size(D, 1)
    [k, v] = tseries(D{i, 2}, D{i, 3}); if D{i, 5}, v = log(v); end
    M = closes(k, v, dd, D{i, 4}); x = f1 / D{i, 6};
    [b, se, d, sd] = two_groups(M(:, 1), x, S1, O1); [b2, se2, d2, sd2] = two_groups(M(:, 2) - M(:, 1), x, S1, O1);
    S.after(end + 1) = struct('name', D{i, 1}, 'close', b, 'close_se', se, 'close_diff', d, 'close_t', d / sd, 'next', b2, 'next_se', se2, 'next_diff', d2, 'next_t', d2 / sd2);
    fprintf('   %-22s | %+6.2f (%.2f) %+6.2f (%.2f) %+8.2f (t = %+.1f) | %+6.2f (%.2f) %+6.2f (%.2f) %+8.2f (t = %+.1f)\n', D{i, 1}, b(1), se(1), b(2), se(2), d, d / sd, b2(1), se2(1), b2(2), se2(2), d2, d2 / sd2);
    % C: the ECB's own news
    Me = closes(k, v, ed, D{i, 4}); ok = S1 & isfinite(M(:, 1)) & isfinite(es); [bb, sb] = ols_hc(M(ok, 1), [ones(sum(ok), 1), x(ok), es(ok) / D{i, 6}]);
    ok2 = eonly & isfinite(Me(:, 1)) & isfinite(xe); [bc, sc] = ols_hc(Me(ok2, 1), [ones(sum(ok2), 1), xe(ok2) / D{i, 6}]);
    S.ecb(end + 1) = struct('name', D{i, 1}, 'boe', bb(2), 'boe_se', sb(2), 'ecb', bb(3), 'ecb_se', sb(3), 'ecb_only', bc(2), 'ecb_only_se', sc(2));
    C{i} = sprintf('   %-22s | %+6.2f (%.2f) %+6.2f (%.2f) | %+6.2f (%.2f)', D{i, 1}, bb(2), sb(2), bb(3), sb(3), bc(2), sc(2));
end
fprintf('\nC. One-day change per bp of each surprise (per 10 bp for stocks and sterling); ECB surprise: %s, %s window\n', strrep(tk{2}, '_', ' '), tk{1});
fprintf('   %-22s | %-29s | %s\n   %-22s | %14s %14s | %14s\n', '', 'shared days', 'ECB days without an MPC announcement', '', 'BoE', 'ECB', 'ECB');
fprintf('%s\n', C{:});

if opt.save_table
    f = fullfile(P.output, 'uk_ecb_muted.csv'); fid = fopen(f, 'w'); fprintf(fid, 'table,series,shared,shared_se,other,other_se,difference,t\n');
    for r = S.window, fprintf(fid, 'window,%s,%.4f,%.4f,%.4f,%.4f,%.4f,%.3f\n', r.name, r.b(1), r.se(1), r.b(2), r.se(2), r.diff, r.diff / r.diff_se); end
    for r = S.after, fprintf(fid, 'close of the day,%s,%.4f,%.4f,%.4f,%.4f,%.4f,%.3f\nnext day only,%s,%.4f,%.4f,%.4f,%.4f,%.4f,%.3f\n', r.name, r.close(1), r.close_se(1), r.close(2), r.close_se(2), r.close_diff, r.close_t, ...
        r.name, r.next(1), r.next_se(1), r.next(2), r.next_se(2), r.next_diff, r.next_t); end
    for r = S.ecb, fprintf(fid, 'on the ECB surprise (shared days; ECB-only days),%s,%.4f,%.4f,%.4f,%.4f,,\n', r.name, r.ecb, r.ecb_se, r.ecb_only, r.ecb_only_se); end
    fclose(fid); fprintf('wrote %s\n', f);
end
if opt.make_figure
    Wd = 13.6; Hh = 4.8; f = figure('visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0 0 Wd Hh], 'PaperUnits', 'inches', 'PaperPosition', [0 0 Wd Hh], 'PaperSize', [Wd Hh]);
    draw(f, S, ptxt); out = fullfile(P.figures, 'uk_ecb_muted.png'); print(f, out, '-dpng', '-r130'); close(f); fprintf('saved %s\n', out);
end
if opt.show_figure
    f = figure('Color', 'w', 'Name', 'A muted response on shared days?', 'NumberTitle', 'off', 'Units', 'normalized', 'OuterPosition', [0.04 0.25 0.92 0.55]); draw(f, S, ptxt); drawnow;
end
end

function [b, se, d, sd] = two_groups(y, x, sh, ot)
% slope of y on x in each group, and the difference (interaction in the pooled regression), robust standard errors
b = nan(1, 2); se = b; G = {sh, ot};
for q = 1:2, ok = G{q} & isfinite(y) & isfinite(x); [bb, ss] = ols_hc(y(ok), [ones(sum(ok), 1), x(ok)]); b(q) = bb(2); se(q) = ss(2); end
ok = (sh | ot) & isfinite(y) & isfinite(x); s = double(sh(ok)); [bb, ss] = ols_hc(y(ok), [ones(sum(ok), 1), s, x(ok), s .* x(ok)]); d = bb(4); sd = ss(4);
end

function M = closes(k, v, dates, sc)
% change from the previous close to the close of the day and to the next close
[k, o] = sort(k); v = v(o); M = nan(numel(dates), 2); [tf, j] = ismember(dates, k);
for i = find(tf(:) & j(:) > 1 & j(:) < numel(k))'
    if k(j(i)) - k(j(i) - 1) <= 5 && k(j(i) + 1) - k(j(i)) <= 5, M(i, :) = sc * (v(j(i):j(i) + 1) - v(j(i) - 1))'; end
end
end

function draw(f, S, ptxt)
navy = hex2rgb('#17365d'); orange = hex2rgb('#d95319'); ink = hex2rgb('#333333'); grey = hex2rgb('#b9c2ce'); cols = {orange, navy};
P3 = {S.window, 'b', 'se', 'a. In the BoE window'; S.after, 'close', 'close_se', 'b. At the close of the day'; S.after, 'next', 'next_se', 'c. Further change by the next close'};
for p = 1:3
    R = P3{p, 1}; n = numel(R); ax = axes('Parent', f, 'Position', [0.05 + (p - 1) * 0.325, 0.24, 0.29, 0.54]); hold(ax, 'on'); hh = zeros(1, 2);
    for i = 1:n
        for q = 1:2
            b = R(i).(P3{p, 2})(q); se = R(i).(P3{p, 3})(q); x = i + (q - 1.5) * 0.3;
            plot(ax, [x x], b + 1.96 * se * [-1 1], '-', 'Color', cols{q}, 'LineWidth', 1.4); hh(q) = plot(ax, x, b, 'o', 'Color', cols{q}, 'MarkerFaceColor', cols{q}, 'MarkerSize', 4.5);
        end
    end
    plot(ax, [0.4 n + 0.6], [0 0], '-', 'Color', grey);
    lab = strrep(strrep(strrep(strrep({R.name}, ' (bp)', ''), ' (%)', ''), 'FTSE All-Share', 'All-Share'), ' per pound', '/GBP');
    set(ax, 'XLim', [0.4 n + 0.6], 'XTick', 1:n, 'XTickLabel', lab, 'FontSize', 7, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
    try, set(ax, 'XTickLabelRotation', 40); catch, end
    title(ax, P3{p, 4}, 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
    if p == 1, ylabel(ax, 'per bp of the front future (per 10 bp: stocks, sterling)', 'FontSize', 8, 'Color', ink); legend(ax, hh, {'shared days', 'other days'}, 'Location', 'southwest', 'Box', 'off', 'FontSize', 8); end
    try, set(ax, 'GridColor', grey); catch, end
end
annotation(f, 'textbox', [0.01 0.89 0.98 0.09], 'String', sprintf('Do UK markets hold back on the days shared with the ECB? MPC announcements %s (95%% intervals)', ptxt), 'EdgeColor', 'none', 'FontSize', 12, 'FontWeight', 'bold', 'Color', navy, 'Interpreter', 'none');
end
