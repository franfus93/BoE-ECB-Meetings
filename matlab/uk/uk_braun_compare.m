function uk_braun_compare(Rv, Rb, labels, opt)
% UK_BRAUN_COMPARE  Two runs of UK_BRAUN_VAR side by side: a table of the
% responses at a few horizons and a figure with the first run and its bands and
% the second run as a line.
%
%   uk_braun_compare(Rv, Rb, labels, opt)
%   Rv, Rb   first outputs of UK_BRAUN_VAR: the run shown with bands, and the
%            run it is compared with (usually all events, database factors)
%   labels   {label of Rv, label of Rb}
%   opt      horizons [0 2 6 12 24 36]; make_figure [true]; show_figure [true];
%            second_bands: also shade the 68% band of the second run [false];
%            name ['uk_braun_compare']; title ['']
% Output: results/figures/<name>.png
if nargin < 4 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('horizons', [0 2 6 12 24 36], 'make_figure', true, 'show_figure', true, 'name', 'uk_braun_compare', 'title', '', 'second_bands', false));
hz = opt.horizons(opt.horizons <= size(Rv.irf, 1) - 1);
fprintf('\nResponses to a shock of one standard deviation, with the wider band of each run in brackets\n');
fprintf('%-20s %-34s', 'variable', 'run'); hl = arrayfun(@(h) sprintf('%d months', h), hz, 'UniformOutput', false); fprintf('%20s', hl{:}); fprintf('\n');
for j = 1:numel(Rv.names)
    for r = 1:2
        if r == 1, R = Rv; else, R = Rb; end
        fprintf('%-20s %-34s', [Rv.names{j} ' (' Rv.units{j} ')'], labels{r});
        for h = hz, fprintf('  %+.3f [%+.2f,%+.2f]', R.irf(h + 1, j), R.lo(h + 1, j, end), R.hi(h + 1, j, end)); end
        fprintf('\n');
    end
end
if ~(opt.make_figure || opt.show_figure), return; end
ttl = opt.title; if isempty(ttl), ttl = sprintf('%s against %s', labels{1}, labels{2}); end
if opt.make_figure
    W = 13.6; Hh = 7.4; outfile = fullfile(P.figures, [opt.name '.png']);
    f = figure('visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0 0 W Hh], 'PaperUnits', 'inches', 'PaperPosition', [0 0 W Hh], 'PaperSize', [W Hh]);
    draw(f, Rv, Rb, labels, ttl, opt.second_bands); print(f, outfile, '-dpng', '-r130'); close(f); fprintf('saved %s\n', outfile);
end
if opt.show_figure
    f = figure('Color', 'w', 'Name', ttl, 'NumberTitle', 'off', 'Units', 'normalized', 'OuterPosition', [0.04 0.06 0.92 0.9]); draw(f, Rv, Rb, labels, ttl, opt.second_bands); drawnow;
end
end

function draw(f, Rv, Rb, labels, ttl, sb)
n = numel(Rv.names); nc = 4; nr = ceil(n / nc); H = size(Rv.irf, 1) - 1; h = 0:H;
navy = hex2rgb('#17365d'); orange = hex2rgb('#d95319'); ink = hex2rgb('#333333'); mute = hex2rgb('#777777');
for j = 1:n
    r = ceil(j / nc); c = j - (r - 1) * nc;
    ax = axes('Parent', f, 'Position', [0.05 + (c - 1) * 0.24, 0.93 - r * 0.40, 0.19, 0.30]); hold(ax, 'on');
    v = [Rv.irf(:, j); Rb.irf(:, j)]; for k = 1:size(Rv.lo, 3), lo = Rv.lo(:, j, k); hi = Rv.hi(:, j, k); v = [v; lo(isfinite(lo)); hi(isfinite(hi))]; end %#ok<AGROW>
    if sb, lo = Rb.lo(:, j, 1); hi = Rb.hi(:, j, 1); v = [v; lo(isfinite(lo)); hi(isfinite(hi))]; end %#ok<AGROW>
    yl = [min(v), max(v)]; yl = yl + [-0.08 0.08] * max(yl(2) - yl(1), 1e-6); cl = @(x) min(max(x, yl(1)), yl(2));
    for k = size(Rv.lo, 3):-1:1, fa = 0.12; if k == 1, fa = 0.24; end, fill(ax, [h fliplr(h)], [cl(Rv.lo(:, j, k)') fliplr(cl(Rv.hi(:, j, k)'))], navy, 'FaceAlpha', fa, 'EdgeColor', 'none'); end
    plot(ax, h, Rv.irf(:, j), '-', 'Color', navy, 'LineWidth', 1.8);
    if sb, fill(ax, [h fliplr(h)], [cl(Rb.lo(:, j, 1)') fliplr(cl(Rb.hi(:, j, 1)'))], orange, 'FaceAlpha', 0.18, 'EdgeColor', 'none'); end
    plot(ax, h, Rb.irf(:, j), '-', 'Color', orange, 'LineWidth', 1.6);
    plot(ax, [0 H], [0 0], '-', 'Color', mute, 'LineWidth', 0.6);
    set(ax, 'XLim', [0 H], 'XTick', 0:12:H, 'YLim', yl, 'Box', 'off', 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, 'TickDir', 'out');
    title(ax, sprintf('%s (%s)', Rv.names{j}, Rv.units{j}), 'FontSize', 9.5, 'FontWeight', 'normal', 'Color', ink, 'Interpreter', 'none');
    if r == nr || j + nc > n, xlabel(ax, 'months', 'FontSize', 8.5, 'Color', ink); end
end
% key in the free panel: drawn by hand, so that no legend resizes the axes
x = 0.05 + mod(n, nc) * 0.24; y = 0.93 - nr * 0.40 + 0.20;
annotation(f, 'line', [x x + 0.03], [y y], 'Color', navy, 'LineWidth', 1.8);
annotation(f, 'textbox', [x + 0.035, y - 0.02, 0.17, 0.04], 'String', labels{1}, 'EdgeColor', 'none', 'FontSize', 9, 'Color', ink, 'Interpreter', 'none', 'VerticalAlignment', 'middle');
annotation(f, 'line', [x x + 0.03], [y - 0.06 y - 0.06], 'Color', orange, 'LineWidth', 1.6);
annotation(f, 'textbox', [x + 0.035, y - 0.08, 0.17, 0.04], 'String', labels{2}, 'EdgeColor', 'none', 'FontSize', 9, 'Color', ink, 'Interpreter', 'none', 'VerticalAlignment', 'middle');
annotation(f, 'textbox', [0.01 0.94 0.98 0.05], 'String', [ttl bandnote(sb)], 'EdgeColor', 'none', 'FontSize', 12, 'FontWeight', 'bold', 'Color', navy, 'Interpreter', 'none');
end

function s = bandnote(sb)
if sb, s = ' (bands: 68% and 90% for the first run, 68% for the second)'; else, s = ' (bands of the first run: 68% and 90%)'; end
end
