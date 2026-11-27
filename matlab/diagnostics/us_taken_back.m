function S = us_taken_back(opt)
% US_TAKEN_BACK  How much of the FOMC window surprise is still there at the close?
% The United States counterpart of uk_ecb_taken_back, with the United Kingdom
% next to it in the figure.
%
%   S = us_taken_back(opt), with the fields of OPT (defaults in brackets)
%   first_year, last_year   scheduled FOMC statements used [1997, 2019]
%   horizons     trading days after the statement at which the daily series is
%                read; 0 is the close of the day [[0 1 5]]
%   min_events   smallest number of statements for a slope to be shown [15]
%   compare_uk   draw the United Kingdom in a second panel [true]
%   uk_exclude   dates left out of the UK shared days in that panel [{}]
%   make_figure [true], show_figure [true], save_table [true]
%
% For each series the change from the close before the statement to the close of
% the day (and later closes) is regressed on the change of the same series in
% the 30-minute window of the US-MPD (Statements sheet). A slope of one means the
% window move is still in the price; below one, part of it is taken back.
%
% Two groups of scheduled statements: those followed by the Chair's press
% conference, which starts after the window has closed, and the others. A
% statement counts as followed by a press conference if it is a meeting with
% projections (column SEP) from April 2011, or any meeting from 2019.
%
% Daily counterparts: Treasury yields of 2, 5 and 10 years and the dollar per
% euro from data/licensed/lseg_daily.csv (skipped without it), and the 2-year
% yield of the fitted Gurkaynak-Sack-Wright curve, which is public.
%
%   S   .rows : struct array with the series, group, n, slope and standard error
%               at each horizon, and the difference between the two groups
%       .uk   : the rows of uk_ecb_taken_back, when compare_uk is true
% Output: results/figures/us_taken_back.png and results/output/us_taken_back.csv.
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('first_year', 1997, 'last_year', 2019, 'horizons', [0 1 5], 'min_events', 15, 'compare_uk', true, 'uk_exclude', {{}}, 'make_figure', true, 'show_figure', true, 'save_table', true));
F = read_mpd_sheet(fullfile(P.raw, 'dl_us', 'USMPD.xlsx'), 'Statements', 'Date'); fd = F.dn(:); fv = datevec(fd); fy = fv(:, 1);
uns = F.v('Unscheduled'); uns = uns(:); sep = F.v('SEP'); sep = sep(:);
g = ~(uns == 1) & fy >= opt.first_year & fy <= opt.last_year; pc = (sep == 1 & fd >= datenum(2011, 4, 1)) | fy >= 2019;
G = {'no press conference', ~pc; 'press conference after', pc}; H = opt.horizons(:)'; nH = numel(H); ptxt = sprintf('%d-%d', opt.first_year, opt.last_year);

Gs = read_table_csv(fullfile(P.data, 'derived', 'us_gsw_daily.csv')); [k2, v2] = tseries(Gs, 'y2');
%     name                          window  scale  dates  values  scale  logs
D = {'Treasury 2 years (fitted)',  'UST2Y', 100,   k2,    v2,     100,   false};
fl = fullfile(P.licensed, 'lseg_daily.csv');
if exist(fl, 'file')
    L = read_table_csv(fl); [ka, va] = tseries(L, 'US2YT=RR|MID_YLD_1'); [kb, vb] = tseries(L, 'US5YT=RR|MID_YLD_1'); [kc, vc] = tseries(L, 'US10YT=RR|MID_YLD_1');
    [kg, vg] = tseries(L, 'GBP=|BID'); [ke, ve] = tseries(L, 'EURGBP=|BID'); [kx, ia, ib] = intersect(kg, ke); vx = vg(ia) .* ve(ib);   % dollars per euro
    D = {'Treasury 2 years', 'UST2Y', 100, ka, va, 100, false; 'Treasury 5 years', 'UST5Y', 100, kb, vb, 100, false; 'Treasury 10 years', 'UST10Y', 100, kc, vc, 100, false; ...
         'dollar per euro', 'EURUSD', 1, kx, vx, 100, true; D{1, :}};
else
    fprintf('data/licensed/lseg_daily.csv not found: only the fitted 2-year yield is used\n');
end

fprintf('\nHow much of the FOMC window surprise is in the price at later closes? Scheduled statements %s (%d, of which %d followed by a press conference)\n', ptxt, sum(g), sum(g & pc));
fprintf('Slope of the change since the close before the statement on the change in the window (robust standard errors)\n');
hs = arrayfun(@(h) sprintf('%-14s', iff(h == 0, 'close', sprintf('+%d days', h))), H, 'UniformOutput', false);
fprintf('   %-26s %-24s %4s | %s| %s\n', 'series', 'statements', 'n', [hs{:}], 'press conference less none, at the close');
S.rows = struct('series', {}, 'group', {}, 'n', {}, 'slope', {}, 'se', {}, 'diff', {}, 'diff_se', {});
for i = 1:size(D, 1)
    w = D{i, 3} * F.v(D{i, 2}); w = w(:); M = after(D{i, 4}, D{i, 5}, fd, D{i, 6}, H, D{i, 7}); ok = g & isfinite(w) & all(isfinite(M), 2);
    df = NaN; ds = NaN; if sum(ok & pc) >= opt.min_events && sum(ok & ~pc) >= opt.min_events, s = double(pc(ok)); [b, se] = ols_hc(M(ok, 1), [ones(sum(ok), 1), s, w(ok), s .* w(ok)]); df = b(4); ds = se(4); end
    Q = [{'all', true(size(fd))}; G];
    for q = 1:size(Q, 1)
        kq = ok & Q{q, 2}; if sum(kq) < opt.min_events, fprintf('   %-26s %-24s %4d | too few\n', D{i, 1}, Q{q, 1}, sum(kq)); continue; end
        b = nan(1, nH); se = b; for h = 1:nH, [bb, ss] = ols_hc(M(kq, h), [ones(sum(kq), 1), w(kq)]); b(h) = bb(2); se(h) = ss(2); end
        r = struct('series', D{i, 1}, 'group', Q{q, 1}, 'n', sum(kq), 'slope', b, 'se', se, 'diff', NaN, 'diff_se', NaN); txt = '';
        if q == 3 && isfinite(df), r.diff = df; r.diff_se = ds; txt = sprintf('%+.2f (%.2f), t = %+.1f', df, ds, df / ds); end
        S.rows(end + 1) = r; cs = arrayfun(@(h) sprintf('%+5.2f (%.2f)  ', b(h), se(h)), 1:nH, 'UniformOutput', false);
        fprintf('   %-26s %-24s %4d | %s| %s\n', D{i, 1}, Q{q, 1}, sum(kq), [cs{:}], txt);
    end
end
S.horizons = H; S.uk = [];
if opt.compare_uk
    U = uk_ecb_taken_back(struct('first_year', opt.first_year, 'last_year', opt.last_year, 'exclude', {opt.uk_exclude}, 'make_figure', false, 'show_figure', false, 'save_table', false)); S.uk = U.rows;
end

if opt.save_table
    f = fullfile(P.output, 'us_taken_back.csv'); fid = fopen(f, 'w'); fprintf(fid, 'series,statements,n');
    for h = H, fprintf(fid, ',slope_%dd,se_%dd', h, h); end, fprintf(fid, ',press_conference_less_none,press_conference_less_none_se\n');
    for r = S.rows
        fprintf(fid, '%s,%s,%d', r.series, r.group, r.n); for h = 1:nH, fprintf(fid, ',%.4f,%.4f', r.slope(h), r.se(h)); end
        fprintf(fid, ',%s,%s\n', num2str(r.diff, '%.4f'), num2str(r.diff_se, '%.4f'));
    end
    fclose(fid); fprintf('wrote %s\n', f);
end
if opt.make_figure
    Wd = 12.5; Hh = 4.9; f = figure('visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0 0 Wd Hh], 'PaperUnits', 'inches', 'PaperPosition', [0 0 Wd Hh], 'PaperSize', [Wd Hh]);
    draw(f, S, ptxt); out = fullfile(P.figures, 'us_taken_back.png'); print(f, out, '-dpng', '-r130'); close(f); fprintf('saved %s\n', out);
end
if opt.show_figure
    f = figure('Color', 'w', 'Name', 'How much of the window surprise is in the close?', 'NumberTitle', 'off', 'Units', 'normalized', 'OuterPosition', [0.05 0.2 0.9 0.6]); draw(f, S, ptxt); drawnow;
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
navy = hex2rgb('#17365d'); orange = hex2rgb('#d95319'); ink = hex2rgb('#333333');
two = ~isempty(S.uk);
us = S.rows(~strcmp({S.rows.group}, 'all')); us = us(cellfun(@isempty, strfind({us.series}, 'fitted')) | numel(unique({us.series})) == 1);
if two
    uk = S.uk(cellfun(@isempty, strfind({S.uk.series}, 'FTSE')) & cellfun(@isempty, strfind({S.uk.series}, 'future')));
    panel(f, [0.06 0.2 0.5 0.6], uk, {'shared with the ECB', 'baseline'}, {'days shared with the ECB', 'no ECB decision that day or earlier in the month'}, 'United Kingdom: MPC announcements', {orange, navy}, ink, true);
    panel(f, [0.62 0.2 0.36 0.6], us, {'press conference after', 'no press conference'}, {'press conference after', 'no press conference'}, 'United States: scheduled FOMC statements', {orange, navy}, ink, false);
else
    panel(f, [0.08 0.2 0.88 0.6], us, {'press conference after', 'no press conference'}, {'press conference after', 'no press conference'}, 'United States: scheduled FOMC statements', {orange, navy}, ink, true);
end
annotation(f, 'textbox', [0.01 0.89 0.98 0.09], 'String', sprintf('How much of the window surprise is in the price at the close? %s (95%% intervals)', ptxt), 'EdgeColor', 'none', 'FontSize', 12, 'FontWeight', 'bold', 'Color', navy, 'Interpreter', 'none');
end

function panel(f, pos, R, groups, labels, ttl, cols, ink, ylab)
grey = hex2rgb('#b9c2ce'); names = unique({R.series}, 'stable'); n = numel(names);
ax = axes('Parent', f, 'Position', pos); hold(ax, 'on');
plot(ax, [0.4 n + 0.6], [1 1], '--', 'Color', grey, 'LineWidth', 1); plot(ax, [0.4 n + 0.6], [0 0], '-', 'Color', grey);
for i = 1:n
    for q = 1:2
        j = find(strcmp({R.series}, names{i}) & strcmp({R.group}, groups{q})); if isempty(j), continue; end
        b = R(j).slope(1); se = R(j).se(1); x = i + (q - 1.5) * 0.3;
        plot(ax, [x x], b + 1.96 * se * [-1 1], '-', 'Color', cols{q}, 'LineWidth', 1.4); plot(ax, x, b, 'o', 'Color', cols{q}, 'MarkerFaceColor', cols{q}, 'MarkerSize', 5);
    end
end
lab = strrep(strrep(strrep(strrep(names, ' per pound', '/GBP'), ' per euro', '/EUR'), ' years', 'y'), ' year', 'y');
set(ax, 'XLim', [0.4 n + 0.6], 'YLim', [-0.5 2], 'XTick', 1:n, 'XTickLabel', lab, 'FontSize', 8, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
try, set(ax, 'GridColor', grey); catch, end
title(ax, ttl, 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
if ylab, ylabel(ax, 'change over the day per unit of the window change', 'FontSize', 9, 'Color', ink); end
for q = 1:2   % key drawn by hand: the same in MATLAB and Octave
    plot(ax, 0.55, -0.12 - (q - 1) * 0.2, 'o', 'Color', cols{q}, 'MarkerFaceColor', cols{q}, 'MarkerSize', 5); text(0.55 + 0.035 * n, -0.12 - (q - 1) * 0.2, labels{q}, 'Parent', ax, 'FontSize', 8, 'Color', ink, 'VerticalAlignment', 'middle');
end
end
