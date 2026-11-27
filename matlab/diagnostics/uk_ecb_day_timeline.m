function uk_ecb_day_timeline(opt)
% UK_ECB_DAY_TIMELINE  Illustration of a day on which the MPC and the ECB both
% decided (the schedule of 1997-2019): the announcements, the measurement windows of the
% UK-MPD and the EA-MPD, and the one-day changes used for the daily series.
%
%   uk_ecb_day_timeline(opt), with make_figure [true] and show_figure [true]
% Output: results/figures/uk_ecb_day_timeline.png.
%
% Times, in London time (CET is one hour ahead all year: both switch to summer
% time on the same days):
%   MPC decision and statement at 12:00. UK-MPD (Braun, Miranda-Agrippino and
%   Saha 2025, Figure 1): measurement window 11:50-12:20, pre-event price the
%   median quote of 11:40-11:50, post-event price the median of 12:20-12:30.
%   ECB press release at 12:45 (13:45 CET), press conference from 13:30 (14:30
%   CET), about an hour. EA-MPD (Altavilla et al. 2019): pre-release quote
%   12:25-12:35, post-release 13:00-13:15, pre-conference 13:15-13:25,
%   post-conference 14:40-14:50; the monetary event window spans both.
%   Daily series (break-even, basis, sterling index, gilt yields) are
%   close-to-close changes, so on a shared day they contain both announcements.
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup(); opt = set_defaults(opt, struct('make_figure', true, 'show_figure', true));
if opt.make_figure
    W = 13.6; Hh = 6.4; f = figure('visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0 0 W Hh], 'PaperUnits', 'inches', 'PaperPosition', [0 0 W Hh], 'PaperSize', [W Hh]);
    draw(f); out = fullfile(P.figures, 'uk_ecb_day_timeline.png'); print(f, out, '-dpng', '-r130'); close(f); fprintf('saved %s\n', out);
end
if opt.show_figure
    f = figure('Color', 'w', 'Name', 'A shared day: MPC and ECB', 'NumberTitle', 'off', 'Units', 'normalized', 'OuterPosition', [0.04 0.15 0.92 0.65]); draw(f); drawnow;
end
end

function draw(f)
navy = hex2rgb('#17365d'); orange = hex2rgb('#d95319'); ink = hex2rgb('#333333'); grey = hex2rgb('#8a94a3'); light = hex2rgb('#e7eaee');
t = @(h, m) h + m / 60;                                  % London clock time in hours
x0 = t(11, 30); x1 = t(17, 0);
ax = axes('Parent', f, 'Position', [0.13 0.14 0.84 0.70]); hold(ax, 'on');
set(ax, 'XLim', [x0 x1], 'YLim', [0 3.2], 'YTick', [], 'XTick', t(11, 30):0.5:t(17, 0), 'FontSize', 9, 'XColor', ink, 'Box', 'off', 'TickDir', 'out');
set(ax, 'XTickLabel', arrayfun(@(h) sprintf('%02d:%02d', floor(h), round(60 * (h - floor(h)))), t(11, 30):0.5:t(17, 0), 'UniformOutput', false));
xlabel(ax, 'London time (CET is one hour later)', 'FontSize', 9.5, 'Color', ink);
for h = t(12, 0):1:t(17, 0), plot(ax, [h h], [0 3.2], ':', 'Color', light, 'LineWidth', 0.8); end
% row labels
rows = {2.6, 'Bank of England', navy; 1.6, 'ECB', orange; 0.6, 'Daily data', ink};
for r = 1:3, text(x0 - 0.06, rows{r, 1}, rows{r, 2}, 'Parent', ax, 'HorizontalAlignment', 'right', 'FontSize', 11, 'FontWeight', 'bold', 'Color', rows{r, 3}); end
% Bank of England
y = 2.6; box_(ax, t(11, 50), t(12, 20), y, 0.28, navy, 0.30);
box_(ax, t(11, 40), t(11, 50), y, 0.28, navy, 0.10); box_(ax, t(12, 20), t(12, 30), y, 0.28, navy, 0.10);
plot(ax, [12 12], [y - 0.32 y + 0.32], '-', 'Color', navy, 'LineWidth', 2.2);
text(12, y + 0.42, '12:00 MPC decision and statement', 'Parent', ax, 'FontSize', 9.5, 'Color', navy, 'HorizontalAlignment', 'center');
text(t(12, 33), y, 'UK-MPD window 11:50-12:20 (quotes 11:40-11:50 and 12:20-12:30)', 'Parent', ax, 'FontSize', 9, 'Color', navy);
% ECB
y = 1.6; box_(ax, t(12, 25), t(12, 35), y, 0.28, orange, 0.12); box_(ax, t(13, 0), t(13, 15), y, 0.28, orange, 0.12);
box_(ax, t(12, 35), t(13, 0), y, 0.28, orange, 0.30);
box_(ax, t(13, 15), t(13, 25), y, 0.28, orange, 0.12); box_(ax, t(13, 25), t(14, 40), y, 0.28, orange, 0.30); box_(ax, t(14, 40), t(14, 50), y, 0.28, orange, 0.12);
plot(ax, [t(12, 45) t(12, 45)], [y - 0.32 y + 0.32], '-', 'Color', orange, 'LineWidth', 2.2);
plot(ax, [t(13, 30) t(13, 30)], [y - 0.32 y + 0.32], '-', 'Color', orange, 'LineWidth', 2.2);
text(t(12, 45), y + 0.42, '12:45 decision (13:45 CET)', 'Parent', ax, 'FontSize', 9.5, 'Color', orange, 'HorizontalAlignment', 'right');
text(t(13, 30), y + 0.42, '13:30 press conference (14:30 CET)', 'Parent', ax, 'FontSize', 9.5, 'Color', orange, 'HorizontalAlignment', 'left');
text(t(14, 55), y, 'EA-MPD windows: release 12:25-13:15, conference 13:15-14:50', 'Parent', ax, 'FontSize', 9, 'Color', orange);
% gap between the two windows
plot(ax, [t(12, 30) t(12, 30)], [2.25 2.45], '-', 'Color', grey, 'LineWidth', 1);
text(t(12, 32), 2.27, 'the UK quotes end at 12:30, before the ECB decision at 12:45', 'Parent', ax, 'FontSize', 8.5, 'Color', grey, 'VerticalAlignment', 'middle');
% daily data
y = 0.6; plot(ax, [x0 t(16, 30)], [y y], '-', 'Color', ink, 'LineWidth', 1.6);
plot(ax, [t(16, 30) t(16, 30)], [y - 0.2 y + 0.2], '-', 'Color', ink, 'LineWidth', 2);
patch(ax, [t(16, 30) - 0.08, t(16, 30), t(16, 30) - 0.08], [y + 0.08, y, y - 0.08], ink, 'EdgeColor', 'none');
text(x0 + 0.03, y + 0.25, 'from the previous close', 'Parent', ax, 'FontSize', 9, 'Color', ink);
text(t(16, 30), y + 0.32, 'close (about 16:00-16:30)', 'Parent', ax, 'FontSize', 9, 'Color', ink, 'HorizontalAlignment', 'center');
text(t(13, 0), y - 0.3, 'one-day changes (break-even, basis, sterling index, gilt yields) contain both announcements', 'Parent', ax, 'FontSize', 9, 'Color', ink, 'HorizontalAlignment', 'center');
annotation(f, 'textbox', [0.01 0.90 0.98 0.08], 'String', 'A day on which the MPC and the ECB both decided: announcements and measurement windows (schedule of 1997-2019)', ...
           'EdgeColor', 'none', 'FontSize', 12, 'FontWeight', 'bold', 'Color', navy, 'Interpreter', 'none');
annotation(f, 'textbox', [0.01 0.005 0.98 0.06], 'String', ['Darker boxes: measurement windows; lighter boxes: the intervals whose median quotes give the prices before and after. ' ...
           'Sources: Braun, Miranda-Agrippino and Saha (2025, Figure 1); Altavilla et al. (2019). The ECB times are those of its calendar over these years.'], ...
           'EdgeColor', 'none', 'FontSize', 8, 'Color', grey, 'Interpreter', 'none');
end

function box_(ax, a, b, y, h, c, alpha)
patch(ax, [a b b a], [y - h / 2, y - h / 2, y + h / 2, y + h / 2], c, 'FaceAlpha', alpha, 'EdgeColor', c, 'LineWidth', 0.6);
end
