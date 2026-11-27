function T = uk_ecb_overlap_surprises(opt)
% UK_ECB_OVERLAP_SURPRISES  The Bank of England and the ECB surprises on the days
% they both decided: a timeline and a scatter.
%
%   T = uk_ecb_overlap_surprises(opt), with the fields of OPT (defaults in brackets)
%   boe          'target': the target factor of the UK-MPD, in basis points of the
%                front short-sterling future (its unit loading); 'FSScm1': the
%                window surprise of the front short-sterling future, bp ['target']
%   ecb_rate     EA-MPD column of the ECB surprise, bp ['OIS_3M']
%   ecb_window   'release': the decision (13:45 CET); 'conference': the press
%                conference; 'event': both ['release']
%   first_year, last_year   [1997, 2019]
%   make_figure [true], show_figure [true], save_table [true]
%
%   T   one row per shared day: {date, BoE surprise, ECB surprise}
% Output: results/figures/uk_ecb_overlap_surprises.png (timeline above, scatter
% below) and results/output/uk_ecb_overlap_surprises.csv. The MPC announced at
% 12:00 London, the ECB at 12:45 London: the two windows do not overlap.
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('boe', 'target', 'ecb_rate', 'OIS_3M', 'ecb_window', 'release', 'first_year', 1997, 'last_year', 2019, ...
    'make_figure', true, 'show_figure', true, 'save_table', true));
sheets = struct('release', 'Press Release Window', 'conference', 'Press Conference Window', 'event', 'Monetary Event Window');
if ~isfield(sheets, opt.ecb_window), error('uk_ecb_overlap_surprises:window', 'ecb_window must be ''release'', ''conference'' or ''event'''); end
E = uk_mpd(P); dd = E.dd(:); mpc = E.isMPC(:);
switch opt.boe
    case 'target', b = 100 * E.T(:); blab = 'BoE: target factor (bp of the front short-sterling future, MPC window)';
    case 'FSScm1', b = 100 * E.col('FSScm1'); b = b(:); blab = 'BoE: front short-sterling future (bp, MPC window)';
    otherwise, error('uk_ecb_overlap_surprises:boe', 'boe must be ''target'' or ''FSScm1''');
end
A = read_mpd_sheet(fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'), sheets.(opt.ecb_window), 'date'); ev = A.v(opt.ecb_rate); ev = ev(:); an = A.dn(:);
if all(~isfinite(ev)), error('uk_ecb_overlap_surprises:rate', 'no column %s in the EA-MPD sheet %s', opt.ecb_rate, sheets.(opt.ecb_window)); end
wl = struct('release', 'decision', 'conference', 'press conference', 'event', 'decision and press conference');
elab = sprintf('ECB: %s (bp, %s window)', strrep(opt.ecb_rate, '_', ' '), wl.(opt.ecb_window));
g = mpc & dd >= datenum(opt.first_year, 1, 1) & dd <= datenum(opt.last_year, 12, 31) & ismember(dd, an);
d = dd(g); bs = b(g); [~, j] = ismember(d, an); es = ev(j); [d, o] = sort(d); bs = bs(o); es = es(o);
ok = isfinite(bs) & isfinite(es); n = sum(ok);
T = [num2cell(d), num2cell(bs), num2cell(es)];
r = corr1(bs(ok), es(ok)); k8 = ok & d ~= datenum(2008, 11, 6); r8 = corr1(bs(k8), es(k8));
rs = corr1(tiedrank_(bs(ok)), tiedrank_(es(ok)));
fprintf('\nShared days %d-%d: %d MPC decisions, %d with both surprises\n  %s\n  %s\n', opt.first_year, opt.last_year, numel(d), n, blab, elab);
fprintf('  correlation %+.2f (rank %+.2f); without 6 November 2008 %+.2f\n', r, rs, r8);
fprintf('  standard deviation: BoE %.1f bp, ECB %.1f bp; same sign on %d of %d days\n', std(bs(ok)), std(es(ok)), sum(sign(bs(ok)) == sign(es(ok)) & bs(ok) ~= 0), n);
[~, o2] = sort(abs(bs(ok)) + abs(es(ok)), 'descend'); dk = d(ok); bk = bs(ok); ek = es(ok);
fprintf('  largest shared days:\n'); for i = o2(1:min(8, end))', fprintf('    %s  BoE %+6.1f bp  ECB %+6.1f bp\n', datestr(dk(i), 'dd mmm yyyy'), bk(i), ek(i)); end
if opt.save_table
    f = fullfile(P.output, 'uk_ecb_overlap_surprises.csv'); fid = fopen(f, 'w'); fprintf(fid, 'date,boe_%s_bp,ecb_%s_%s_bp\n', opt.boe, opt.ecb_rate, opt.ecb_window);
    for i = 1:numel(d), fprintf(fid, '%s,%s,%s\n', datestr(d(i), 'yyyy-mm-dd'), num(bs(i)), num(es(i))); end
    fclose(fid); fprintf('wrote %s\n', f);
end
ttl = sprintf('Bank of England and ECB surprises on the days they both decided, %d-%d (%d days)', opt.first_year, opt.last_year, n);
sub = sprintf('correlation %+.2f, %+.2f without 6 November 2008', r, r8);
if opt.make_figure
    W = 13.6; Hh = 8.6; f = figure('visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0 0 W Hh], 'PaperUnits', 'inches', 'PaperPosition', [0 0 W Hh], 'PaperSize', [W Hh]);
    draw(f, d(ok), bs(ok), es(ok), blab, elab, ttl, sub, opt); out = fullfile(P.figures, 'uk_ecb_overlap_surprises.png'); print(f, out, '-dpng', '-r130'); close(f); fprintf('saved %s\n', out);
end
if opt.show_figure
    f = figure('Color', 'w', 'Name', 'BoE and ECB surprises on shared days', 'NumberTitle', 'off', 'Units', 'normalized', 'OuterPosition', [0.04 0.05 0.92 0.9]);
    draw(f, d(ok), bs(ok), es(ok), blab, elab, ttl, sub, opt); drawnow;
end
end

function draw(f, d, b, e, blab, elab, ttl, sub, opt)
navy = hex2rgb('#17365d'); orange = hex2rgb('#d95319'); ink = hex2rgb('#333333'); grey = hex2rgb('#b9c2ce');
ys = opt.first_year:opt.last_year; xt = datenum(ys(1:2:end), 1, 1); xl = arrayfun(@num2str, ys(1:2:end), 'UniformOutput', false);
% timeline: the two surprises of each shared day side by side
ax = axes('Parent', f, 'Position', [0.06 0.53 0.92 0.36]); hold(ax, 'on');
off = 9;                                                  % days: BoE just left of the date, ECB just right
for i = 1:numel(d)
    plot(ax, [d(i) - off, d(i) - off], [0 b(i)], '-', 'Color', navy, 'LineWidth', 1.6);
    plot(ax, [d(i) + off, d(i) + off], [0 e(i)], '-', 'Color', orange, 'LineWidth', 1.6);
end
h1 = plot(ax, d - off, b, 'o', 'Color', navy, 'MarkerFaceColor', navy, 'MarkerSize', 3.5);
h2 = plot(ax, d + off, e, 's', 'Color', orange, 'MarkerFaceColor', orange, 'MarkerSize', 3.5);
plot(ax, [datenum(opt.first_year, 1, 1) datenum(opt.last_year + 1, 1, 1)], [0 0], '-', 'Color', grey);
set(ax, 'XLim', [datenum(opt.first_year, 1, 1) datenum(opt.last_year + 1, 1, 1)], 'XTick', xt, 'XTickLabel', xl, 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, ...
        'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
ylabel(ax, 'surprise (bp)', 'FontSize', 9, 'Color', ink);
legend(ax, [h1 h2], {blab, elab}, 'Location', 'southwest', 'Box', 'off', 'FontSize', 8.5, 'Interpreter', 'none');
title(ax, 'Each shared day: the MPC decision at 12:00 London (circle, left) and the ECB decision at 12:45 London (square, right)', 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
% scatter
ax2 = axes('Parent', f, 'Position', [0.30 0.08 0.40 0.34]); hold(ax2, 'on');
plot(ax2, b, e, 'o', 'Color', navy, 'MarkerFaceColor', navy, 'MarkerSize', 4);
lim = max(abs([b; e])) * 1.1; plot(ax2, [-lim lim], [0 0], '-', 'Color', grey); plot(ax2, [0 0], [-lim lim], '-', 'Color', grey);
for dt = [datenum(2008, 11, 6), datenum(2008, 10, 8)]
    k = find(d == dt, 1); if ~isempty(k), text(b(k), e(k), ['  ' datestr(dt, 'dd mmm yyyy')], 'Parent', ax2, 'FontSize', 8.5, 'Color', ink, 'VerticalAlignment', 'middle'); end
end
set(ax2, 'XLim', [-lim lim], 'YLim', [-lim lim], 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out');
xlabel(ax2, 'BoE surprise (bp)', 'FontSize', 9, 'Color', ink); ylabel(ax2, 'ECB surprise (bp)', 'FontSize', 9, 'Color', ink);
title(ax2, sub, 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
annotation(f, 'textbox', [0.01 0.94 0.98 0.05], 'String', ttl, 'EdgeColor', 'none', 'FontSize', 12, 'FontWeight', 'bold', 'Color', navy, 'Interpreter', 'none');
try, set(ax, 'GridColor', grey); catch, end
end

function r = tiedrank_(x)
[~, o] = sort(x); r = zeros(size(x)); r(o) = 1:numel(x);
end

function s = num(x)
if isfinite(x), s = sprintf('%.4g', x); else, s = ''; end
end
