function [T, S] = uk_ecb_overlap(opt)
% UK_ECB_OVERLAP  When the MPC decided on the same day as the ECB: a timeline of
% the UK-MPD events, the day of the month and the time of the announcements, and
% the number of shared days by year.
%
%   [T, S] = uk_ecb_overlap(opt), with the fields of OPT (defaults in brackets)
%   events       'decisions': MPC announcements; 'all': also the press
%                conferences ['decisions']
%   first_year, last_year   [1997, 2019]
%   make_figure [true], show_figure [true], save_table [true]
%
%   T   one row per year: {year, events, on an ECB decision day, other days}
%   S   timing by group ('ecb', 'other', and the same within 1999-2014 as
%       'ecb_9914', 'other_9914'): number of events, day of the month (mean,
%       median, shares in days 1-7, 8-14, 15-21, 22 on), days left in the month,
%       share on a Thursday, and the London announcement times with their counts
% Output: results/figures/uk_ecb_overlap.png (timeline; day of the month of each
% decision; counts by year) and results/output/uk_ecb_overlap.csv (one row per
% event: date, weekday, day of the month, London time, MPC announcement or press
% conference, ECB decision on the same day).
% ECB decision days are the dates of the EA-MPD monetary event window. The UK-MPD
% times are in UTC; they are converted to London time (UTC+1 from the last Sunday
% of March to the last Sunday of October).
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('events', 'decisions', 'first_year', 1997, 'last_year', 2019, 'make_figure', true, 'show_figure', true, 'save_table', true));
E = uk_mpd(P); dd = E.dd(:); mpc = E.isMPC(:); tt = excel2datenum(E.col('Datetime')); tt = tt(:);
A = read_mpd_sheet(fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'), 'Monetary Event Window', 'date'); ecb = ismember(dd, A.dn(:));
g = dd >= datenum(opt.first_year, 1, 1) & dd <= datenum(opt.last_year, 12, 31);
if strcmp(opt.events, 'decisions'), g = g & mpc; elseif ~strcmp(opt.events, 'all'), error('uk_ecb_overlap:events', 'events must be ''decisions'' or ''all'''); end
d = dd(g); e = ecb(g); m = mpc(g); t = tt(g); [d, o] = sort(d); e = e(o); m = m(o); t = t(o);
dv = datevec(d); yr = dv(:, 1); dom = dv(:, 3); ys = (opt.first_year:opt.last_year)';
lon = london_time(t); left = arrayfun(@(i) eomday(dv(i, 1), dv(i, 2)) - dom(i), (1:numel(d))'); wd = weekday(d);

% ---- counts by year ----
T = cell(numel(ys), 4); for i = 1:numel(ys), k = yr == ys(i); T(i, :) = {ys(i), sum(k), sum(k & e), sum(k & ~e)}; end
fprintf('UK-MPD %s, %d-%d: %d events, %d on the day of an ECB decision (first %s, last %s)\n', opt.events, opt.first_year, opt.last_year, numel(d), sum(e), ...
        datestr(min(d(e)), 'dd mmm yyyy'), datestr(max(d(e)), 'dd mmm yyyy'));
fprintf('  year   events   ECB same day   other days\n');
for i = 1:numel(ys), fprintf('  %d   %6d   %12d   %10d\n', T{i, :}); end

% ---- timing: day of the month, weekday, time of the announcement ----
in9914 = yr >= 1999 & yr <= 2014;
G = {'ecb', 'ECB decision the same day', e; 'other', 'other days', ~e; 'ecb_9914', 'ECB decision the same day, 1999-2014', e & in9914; 'other_9914', 'other days, 1999-2014', ~e & in9914};
S = struct();
fprintf('\nTiming of the %s (London time)\n', opt.events);
fprintf('  %-38s %5s %9s %7s %6s %6s %6s %6s %10s %9s   %s\n', 'group', 'n', 'mean day', 'median', '1-7', '8-14', '15-21', '22+', 'days left', 'Thursday', 'announcement times');
for r = 1:size(G, 1)
    k = G{r, 3}; x = dom(k); u = unique(lon(k)); cnt = arrayfun(@(v) sum(lon(k) == v), u);
    s = struct('n', sum(k), 'mean_day', mean(x), 'median_day', median(x), 'share_1_7', mean(x <= 7), 'share_8_14', mean(x > 7 & x <= 14), ...
               'share_15_21', mean(x > 14 & x <= 21), 'share_22', mean(x > 21), 'days_left', mean(left(k)), 'thursday', mean(wd(k) == 5), 'times', u, 'time_counts', cnt);
    S.(G{r, 1}) = s;
    tx = strjoin(arrayfun(@(v, c) sprintf('%s (%d)', hhmm(v), c), u(:)', cnt(:)', 'UniformOutput', false), ', ');
    fprintf('  %-38s %5d %9.1f %7.1f %5.0f%% %5.0f%% %5.0f%% %5.0f%% %10.1f %8.0f%%   %s\n', G{r, 2}, s.n, s.mean_day, s.median_day, 100 * s.share_1_7, 100 * s.share_8_14, ...
            100 * s.share_15_21, 100 * s.share_22, s.days_left, 100 * s.thursday, tx);
end
fprintf(['  On a shared day the MPC announced first. The ECB published its decision at 13:45 CET (12:45 London) and held its press\n' ...
         '  conference at 14:30 CET (13:30 London) over these years: from the ECB''s calendar, not from the data.\n']);

% ---- output ----
if opt.save_table
    f = fullfile(P.output, 'uk_ecb_overlap.csv'); fid = fopen(f, 'w'); fprintf(fid, 'date,weekday,day_of_month,time_london,mpc_announcement,ecb_decision_same_day\n');
    for i = 1:numel(d), fprintf(fid, '%s,%s,%d,%s,%d,%d\n', datestr(d(i), 'yyyy-mm-dd'), datestr(d(i), 'ddd'), dom(i), hhmm(lon(i)), m(i), e(i)); end
    fclose(fid); fprintf('wrote %s\n', f);
end
if opt.make_figure
    W = 13.6; Hh = 8.6; f = figure('visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0 0 W Hh], 'PaperUnits', 'inches', 'PaperPosition', [0 0 W Hh], 'PaperSize', [W Hh]);
    draw(f, d, e, dom, ys, T, S, opt); out = fullfile(P.figures, 'uk_ecb_overlap.png'); print(f, out, '-dpng', '-r130'); close(f); fprintf('saved %s\n', out);
end
if opt.show_figure
    f = figure('Color', 'w', 'Name', 'MPC and ECB decisions', 'NumberTitle', 'off', 'Units', 'normalized', 'OuterPosition', [0.04 0.05 0.92 0.9]); draw(f, d, e, dom, ys, T, S, opt); drawnow;
end
end

function h = london_time(t)
% hour of the day in London (decimal hours) of UTC times T
v = datevec(t); h = v(:, 4) + v(:, 5) / 60 + v(:, 6) / 3600;
for i = 1:numel(t)
    y = v(i, 1); ls = @(mo) datenum(y, mo, eomday(y, mo)) - mod(weekday(datenum(y, mo, eomday(y, mo))) - 1, 7);   % last Sunday of the month
    if t(i) >= ls(3) + 1 / 24 && t(i) < ls(10) + 1 / 24, h(i) = h(i) + 1; end
end
end

function s = hhmm(h)
s = sprintf('%02d:%02d', floor(h + 1e-9), round(60 * (h - floor(h + 1e-9))));
end

function draw(f, d, e, dom, ys, T, S, opt)
navy = hex2rgb('#17365d'); orange = hex2rgb('#d95319'); ink = hex2rgb('#333333'); grey = hex2rgb('#b9c2ce');
x0 = datenum(opt.first_year, 1, 1); x1 = datenum(opt.last_year + 1, 1, 1); xt = datenum(ys(1:2:end), 1, 1); xl = arrayfun(@num2str, ys(1:2:end), 'UniformOutput', false);
% 1. timeline
ax = axes('Parent', f, 'Position', [0.06 0.78 0.92 0.11]); hold(ax, 'on');
for i = 1:numel(d)
    if e(i), plot(ax, [d(i) d(i)], [0.05 0.95], '-', 'Color', orange, 'LineWidth', 1.4); else, plot(ax, [d(i) d(i)], [0.05 0.95], '-', 'Color', navy, 'LineWidth', 1.0); end
end
set(ax, 'XLim', [x0 x1], 'YLim', [0 1], 'YTick', [], 'XTick', xt, 'XTickLabel', xl, 'FontSize', 8.5, 'XColor', ink, 'Box', 'off', 'TickDir', 'out');
title(ax, 'Each MPC decision: orange on the day of an ECB decision, navy on other days', 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
% 2. day of the month
ax3 = axes('Parent', f, 'Position', [0.06 0.45 0.92 0.24]); hold(ax3, 'on');
plot(ax3, d(~e), dom(~e), 'o', 'Color', navy, 'MarkerFaceColor', navy, 'MarkerSize', 4);
plot(ax3, d(e), dom(e), 'o', 'Color', orange, 'MarkerFaceColor', orange, 'MarkerSize', 4);
set(ax3, 'XLim', [x0 x1], 'YLim', [0 31], 'YTick', [1 7 14 21 28], 'XTick', xt, 'XTickLabel', xl, 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
ylabel(ax3, 'day of the month', 'FontSize', 9, 'Color', ink);
title(ax3, sprintf(['Day of the month of each decision: on ECB days mean %.1f, %.0f%% in the first week; on other days mean %.1f, %.0f%% in the first week. ' ...
      'All announced at %s London'], S.ecb.mean_day, 100 * S.ecb.share_1_7, S.other.mean_day, 100 * S.other.share_1_7, timestr(S)), 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
% 3. counts by year
ax2 = axes('Parent', f, 'Position', [0.06 0.07 0.92 0.28]); hold(ax2, 'on');
on = cell2mat(T(:, 3)); off = cell2mat(T(:, 4));
b = bar(ax2, ys, [on off], 'stacked', 'BarWidth', 0.75); set(b(1), 'FaceColor', orange, 'EdgeColor', 'none'); set(b(2), 'FaceColor', navy, 'EdgeColor', 'none');
set(ax2, 'XLim', [ys(1) - 0.6, ys(end) + 0.6], 'YLim', [0 15], 'YTick', 0:3:12, 'XTick', ys(1:2:end), 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
ylabel(ax2, 'MPC decisions in the year', 'FontSize', 9, 'Color', ink);
legend(ax2, {'on the day of an ECB decision', 'other days'}, 'Location', 'north', 'Orientation', 'horizontal', 'Box', 'off', 'FontSize', 9);
annotation(f, 'textbox', [0.01 0.94 0.98 0.05], 'String', sprintf('MPC decisions on the same day as an ECB decision, %d-%d: %d of %d', opt.first_year, opt.last_year, sum(e), numel(e)), ...
           'EdgeColor', 'none', 'FontSize', 12, 'FontWeight', 'bold', 'Color', navy, 'Interpreter', 'none');
try, set(ax2, 'GridColor', grey); set(ax3, 'GridColor', grey); catch, end
end

function s = timestr(S)
u = unique([S.ecb.times(:); S.other.times(:)]);
s = strjoin(arrayfun(@hhmm, u(:)', 'UniformOutput', false), ' or ');
end
