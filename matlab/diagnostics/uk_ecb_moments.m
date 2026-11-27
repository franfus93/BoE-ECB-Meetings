function S = uk_ecb_moments(opt)
% UK_ECB_MOMENTS  Mean and dispersion of the UK-MPD window surprises at each
% maturity, on the MPC announcements that fell on the day of an ECB decision and
% on the others.
%
%   S = uk_ecb_moments(opt), with the fields of OPT (defaults in brackets)
%   first_year, last_year   sample of the MPC announcements [1997, 2019]
%   period       [first last]: a second table on these years, when 123 of the
%                126 shared days fell [1999 2014]; [] = none
%   events       'decisions': MPC announcements; 'all': also the press conferences
%                ['decisions']
%   comparison   the group the shared days are compared with: 'other', every
%                event not on the day of an ECB decision; 'baseline', the events
%                with no ECB decision earlier in the calendar month and none the
%                same day (the 95 events of 1997-2019 with events = 'all')
%                ['other']
%   exclude      dates left out of a second set of columns for the shared days,
%                of the tests and of the sub-period table, 'yyyy-mm-dd'; {} = every
%                announcement is used and the second set of columns is dropped
%                [{'2008-11-06'}]
%   subperiods   cell array of [first last]: the standard deviations of the first
%                and fourth futures, the 10-year gilt and the target factor are
%                also printed for these years, with the slope of the fourth future
%                on the first [{[1997 2000], [2001 2007], [2008 2014], [2015 2019]}]
%   figure_left  left panels of the figure: 'mean_abs', the mean absolute value;
%                'mean', the mean ['mean_abs']
%   make_figure [true], show_figure [true], save_table [true]
%
% Series (basis points; hundredths of a per cent for the stock index and the two
% exchange rates): the four short-sterling futures, the gilt yields at 1,
% 2, 5 and 10 years, and the target, path and QE factors (the factors have unit
% loadings on the first future, the fourth future and the 10-year gilt).
% For each: number of events, mean, standard deviation and mean absolute value by
% group; the difference of the means with its t statistic (unequal variances);
% the difference of the mean absolute values with its t statistic; the ratio of
% the standard deviations with the Brown-Forsythe statistic (a t test of the
% absolute deviations from the group median, robust to fat tails).
% The tests leave out the dates in EXCLUDE (none if it is empty).
%
%   S.<sample>  one struct per series: name, n, mean, sd, mad for 'shared',
%               'shared_ex', 'other'; t_mean, abs_diff, t_abs, sd_ratio, t_bf
% Output: results/figures/uk_ecb_moments.png and results/output/uk_ecb_moments.csv
% (uk_ecb_moments_baseline with comparison = 'baseline').
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('first_year', 1997, 'last_year', 2019, 'period', [1999 2014], 'events', 'decisions', 'comparison', 'other', 'exclude', {{'2008-11-06'}}, 'subperiods', {{[1997 2000], [2001 2007], [2008 2014], [2015 2019]}}, 'figure_left', 'mean_abs', 'make_figure', true, 'show_figure', true, 'save_table', true));
E = uk_mpd(P); dd = E.dd(:); mpc = E.isMPC(:); dv = datevec(dd);
A = read_mpd_sheet(fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'), 'Monetary Event Window', 'date'); ecb = ismember(dd, A.dn(:));
if ~any(strcmp(opt.events, {'decisions', 'all'})), error('uk_ecb_moments:events', 'events must be ''decisions'' or ''all'''); end
if ~any(strcmp(opt.comparison, {'other', 'baseline'})), error('uk_ecb_moments:comparison', 'comparison must be ''other'' or ''baseline'''); end
evs = mpc; if strcmp(opt.events, 'all'), evs = dd < datenum(2099, 1, 1); end
cmask = ~ecb; clab = 'other days'; cshort = 'other'; sfx = '';
if strcmp(opt.comparison, 'baseline')
    edn = sort(A.dn(:)); edv = datevec(edn); eym = 100 * edv(:, 1) + edv(:, 2); uym = 100 * dv(:, 1) + dv(:, 2);
    cmask = ~ecb & ~arrayfun(@(i) any(eym == uym(i) & edn < dd(i)), (1:numel(dd))'); clab = 'baseline: no ECB earlier in the month'; cshort = 'baseline'; sfx = '_baseline';
end
ex = opt.exclude; if ischar(ex), ex = {ex}; end
noex = isempty(ex);
exd = cellfun(@(s) datenum(s, 'yyyy-mm-dd'), ex); keep = ~ismember(dd, exd);
V = {'Short sterling 1', 'FSScm1'; 'Short sterling 2', 'FSScm2'; 'Short sterling 3', 'FSScm3'; 'Short sterling 4', 'FSScm4'; ...
     'Gilt 1 year', 'GB1YT=RR'; 'Gilt 2 years', 'GB2YT=RR'; 'Gilt 5 years', 'GB5YT=RR'; 'Gilt 10 years', 'GB10YT=RR'};
X = zeros(numel(dd), size(V, 1)); for j = 1:size(V, 1), x = E.col(V{j, 2}); X(:, j) = 100 * x(:); end
X = [X, 100 * E.T(:), 100 * E.P(:), 100 * E.Q(:)]; names = [V(:, 1)', {'Target factor', 'Path factor', 'QE factor'}];
xs = E.col('.FTAS'); xd = E.col('GBP='); xu = E.col('EURGBP=');                      % stock prices and exchange rates, in hundredths of a per cent
X = [X, 100 * xs(:), 100 * xd(:), -100 * xu(:)]; names = [names, {'FTSE All-Share', 'Dollar per pound', 'Euro per pound'}];
samples = {sprintf('%d-%d', opt.first_year, opt.last_year), dv(:, 1) >= opt.first_year & dv(:, 1) <= opt.last_year};
if ~isempty(opt.period), samples(end + 1, :) = {sprintf('%d-%d', opt.period(1), opt.period(2)), dv(:, 1) >= opt.period(1) & dv(:, 1) <= opt.period(2)}; end
extxt = strjoin(cellfun(@(s) datestr(datenum(s, 'yyyy-mm-dd'), 'dd mmm yyyy'), ex, 'UniformOutput', false), ', ');
S = struct(); R = cell(size(samples, 1), 1);
for p = 1:size(samples, 1)
    g = evs & samples{p, 2};
    fprintf('\nWindow surprises of the MPC announcements, %s, in basis points (shared: on the day of an ECB decision)\n', samples{p, 1});
    if noex
        fprintf('%-18s | %-26s | %-26s | %s\n', '', 'shared days', clab, ['shared against ' cshort]);
        fprintf('%-18s | %4s %6s %6s %6s | %4s %6s %6s %6s | %10s %6s %9s %6s %10s %6s\n', 'series', 'n', 'mean', 's.d.', '|x|', 'n', 'mean', 's.d.', '|x|', 'mean diff', 't', '|x| diff', 't', 's.d. ratio', 'B-F t');
    else
        fprintf('%-18s | %-26s | %-26s | %-26s | %s\n', '', 'shared days', ['shared, without ' extxt], clab, ['shared (without) against ' cshort]);
        fprintf('%-18s | %4s %6s %6s %6s | %4s %6s %6s %6s | %4s %6s %6s %6s | %10s %6s %9s %6s %10s %6s\n', 'series', 'n', 'mean', 's.d.', '|x|', 'n', 'mean', 's.d.', '|x|', 'n', 'mean', 's.d.', '|x|', 'mean diff', 't', '|x| diff', 't', 's.d. ratio', 'B-F t');
    end
    r = struct('name', {}, 'shared', {}, 'shared_ex', {}, 'other', {}, 'mean_diff', {}, 't_mean', {}, 'abs_diff', {}, 't_abs', {}, 'sd_ratio', {}, 't_bf', {});
    for j = 1:numel(names)
        x = X(:, j); a = x(g & ecb & isfinite(x)); b = x(g & ecb & keep & isfinite(x)); c = x(g & cmask & isfinite(x));
        ma = mom(a); mb = mom(b); mc = mom(c);
        tm = (mb.mean - mc.mean) / sqrt(mb.sd ^ 2 / mb.n + mc.sd ^ 2 / mc.n);
        zb = abs(b - median(b)); zc = abs(c - median(c)); tbf = (mean(zb) - mean(zc)) / sqrt(var(zb) / numel(zb) + var(zc) / numel(zc));
        ta = (mb.mad - mc.mad) / sqrt(mb.sd_abs ^ 2 / mb.n + mc.sd_abs ^ 2 / mc.n);
        r(end + 1) = struct('name', names{j}, 'shared', ma, 'shared_ex', mb, 'other', mc, 'mean_diff', mb.mean - mc.mean, 't_mean', tm, 'abs_diff', mb.mad - mc.mad, 't_abs', ta, 'sd_ratio', mb.sd / mc.sd, 't_bf', tbf); %#ok<AGROW>
        fprintf('%-18s | %4d %+6.2f %6.2f %6.2f |', names{j}, ma.n, ma.mean, ma.sd, ma.mad);
        if ~noex, fprintf(' %4d %+6.2f %6.2f %6.2f |', mb.n, mb.mean, mb.sd, mb.mad); end
        fprintf(' %4d %+6.2f %6.2f %6.2f | %+10.2f %+6.1f %+9.2f %+6.1f %10.2f %+6.1f\n', mc.n, mc.mean, mc.sd, mc.mad, mb.mean - mc.mean, tm, mb.mad - mc.mad, ta, mb.sd / mc.sd, tbf);
    end
    fprintf('|x|: mean absolute value. t: of the difference before it, unequal variances. B-F t: Brown-Forsythe test of equal dispersion; beyond 2 in absolute value the groups differ at about 5%%.\n');
    S.(['y' strrep(samples{p, 1}, '-', '_')]) = r; R{p} = r;
end
% ---- by sub-period: where the dispersion of each group comes from ----
jj = [1 4 8 9]; S.subperiods = struct('years', {}, 'group', {}, 'n', {}, 'sd', {}, 'mean_abs', {}, 'slope', {}, 'slope_se', {});
if ~isempty(opt.subperiods)
    wtx = ''; if ~noex, wtx = ['; without ' extxt]; end
    fprintf('\nBy sub-period (bp%s): mean absolute value, standard deviation, and the slope of the fourth future on the first (robust standard error)\n', wtx);
    fprintf('%-10s %-8s %4s | %-35s | %-35s | %s\n', '', '', '', 'mean absolute value', 'standard deviation', '');
    fprintf('%-10s %-8s %4s | %8s %8s %8s %8s | %8s %8s %8s %8s | %s\n', 'years', 'days', 'n', 'future 1', 'future 4', 'gilt 10y', 'target', 'future 1', 'future 4', 'gilt 10y', 'target', 'slope 4 on 1');
    for p = 1:numel(opt.subperiods)
        yy = opt.subperiods{p}; G = {'shared', ecb; cshort, cmask};
        for q = 1:2
            ok = evs & keep & dv(:, 1) >= yy(1) & dv(:, 1) <= yy(end) & G{q, 2} & all(isfinite(X(:, jj)), 2); n = sum(ok); if n < 5, fprintf('%d-%d  %-12s %4d   (too few)\n', yy(1), yy(end), G{q, 1}, n); continue; end
            [bb, ss] = ols_hc(X(ok, 4), [ones(n, 1), X(ok, 1)]); sd = std(X(ok, jj)); ab = mean(abs(X(ok, jj)));
            S.subperiods(end + 1) = struct('years', yy, 'group', G{q, 1}, 'n', n, 'sd', sd, 'mean_abs', ab, 'slope', bb(2), 'slope_se', ss(2));
            fprintf('%d-%d  %-8s %4d | %8.1f %8.1f %8.1f %8.1f | %8.1f %8.1f %8.1f %8.1f | %.2f (%.2f)\n', yy(1), yy(end), G{q, 1}, n, ab, sd, bb(2), ss(2));
        end
    end
end
if opt.save_table
    f = fullfile(P.output, ['uk_ecb_moments' sfx '.csv']); fid = fopen(f, 'w'); fprintf(fid, 'sample,series,group,n,mean_bp,sd_bp,mean_abs_bp,mean_diff_vs_other,t_mean,mean_abs_diff_vs_other,t_mean_abs,sd_ratio_vs_other,t_brown_forsythe\n');
    for p = 1:numel(R)
        for j = 1:numel(R{p})
            r = R{p}(j); gl = {'shared', r.shared; ['shared without ' extxt], r.shared_ex; cshort, r.other}; qt = 2;
            if noex, gl = gl([1 3], :); qt = 1; end
            for q = 1:size(gl, 1)
                m = gl{q, 2}; fprintf(fid, '%s,%s,"%s",%d,%.4f,%.4f,%.4f', samples{p, 1}, r.name, gl{q, 1}, m.n, m.mean, m.sd, m.mad);
                if q == qt, fprintf(fid, ',%.4f,%.3f,%.4f,%.3f,%.4f,%.3f\n', r.mean_diff, r.t_mean, r.abs_diff, r.t_abs, r.sd_ratio, r.t_bf); else, fprintf(fid, ',,,,,,\n'); end
            end
        end
    end
    fclose(fid); fprintf('wrote %s\n', f);
end
if opt.make_figure
    W = 13.6; Hh = 4.1 * numel(R) + 1.1; f = figure('visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0 0 W Hh], 'PaperUnits', 'inches', 'PaperPosition', [0 0 W Hh], 'PaperSize', [W Hh]);
    draw(f, R, samples(:, 1), extxt, opt.figure_left, clab); out = fullfile(P.figures, ['uk_ecb_moments' sfx '.png']); print(f, out, '-dpng', '-r130'); close(f); fprintf('saved %s\n', out);
end
if opt.show_figure
    f = figure('Color', 'w', 'Name', 'Surprises on shared and other days', 'NumberTitle', 'off', 'Units', 'normalized', 'OuterPosition', [0.04 0.05 0.92 0.9]); draw(f, R, samples(:, 1), extxt, opt.figure_left, clab); drawnow;
end
end

function m = mom(x)
m = struct('n', numel(x), 'mean', mean(x), 'sd', std(x), 'mad', mean(abs(x)), 'sd_abs', std(abs(x)));
end

function draw(f, R, stxt, extxt, left, clab)
navy = hex2rgb('#17365d'); orange = hex2rgb('#d95319'); pale = hex2rgb('#f0b79c'); ink = hex2rgb('#333333'); grey = hex2rgb('#b9c2ce'); np = numel(R);
for p = 1:np
    r = R{p}; n = numel(r); slot = 0.86 / np; y0 = 0.14 / (np + 1) + 0.03 + (np - p) * slot; h = slot - 0.10 - 0.03 / np;
    lab = strrep(strrep(strrep(strrep(strrep(strrep(strrep({r.name}, 'Short sterling', 'Fut.'), ' factor', ''), ' years', 'y'), ' year', 'y'), 'FTSE All-Share', 'FTSE'), 'Dollar per pound', 'USD'), 'Euro per pound', 'EUR');
    % means with 95% intervals
    ax = axes('Parent', f, 'Position', [0.06 y0 0.40 h]); hold(ax, 'on'); G = {'shared_ex', orange, -0.15; 'other', navy, 0.15};
    for q = 1:2
        for j = 1:n
            m = r(j).(G{q, 1}); x = j + G{q, 3}; if strcmp(left, 'mean'), v = m.mean; e = m.sd; else, v = m.mad; e = m.sd_abs; end
            plot(ax, [x x], v + 1.96 * e / sqrt(m.n) * [-1 1], '-', 'Color', G{q, 2}, 'LineWidth', 1.4);
            plot(ax, x, v, 'o', 'Color', G{q, 2}, 'MarkerFaceColor', G{q, 2}, 'MarkerSize', 4.5);
        end
    end
    plot(ax, [0.4 n + 0.6], [0 0], '-', 'Color', grey);
    set(ax, 'XLim', [0.4 n + 0.6], 'XTick', 1:n, 'XTickLabel', lab, 'FontSize', 7.5, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
    wt = ''; if ~isempty(extxt), wt = [' without ' extxt]; end
    if strcmp(left, 'mean'), yl = 'mean (bp)'; tl = 'Mean surprise'; else, yl = 'mean absolute value (bp)'; tl = 'Mean absolute surprise'; yq = get(ax, 'YLim'); set(ax, 'YLim', [0 yq(2)]); end
    ylabel(ax, yl, 'FontSize', 9, 'Color', ink);
    title(ax, sprintf('%s with 95%% interval, %s (orange: shared days%s; navy: %s)', tl, stxt{p}, wt, clab), 'FontSize', 9.5, 'FontWeight', 'normal', 'Color', ink);
    % standard deviations
    ax2 = axes('Parent', f, 'Position', [0.56 y0 0.42 h]); hold(ax2, 'on');
    sdv = [arrayfun(@(s) s.shared.sd, r)', arrayfun(@(s) s.shared_ex.sd, r)', arrayfun(@(s) s.other.sd, r)'];
    if isempty(extxt)
        b = bar(ax2, 1:n, sdv(:, [1 3]), 'BarWidth', 0.8); set(b(1), 'FaceColor', orange, 'EdgeColor', 'none'); set(b(2), 'FaceColor', navy, 'EdgeColor', 'none'); lg = {'shared days', clab};
    else
        b = bar(ax2, 1:n, sdv, 'BarWidth', 0.85); set(b(1), 'FaceColor', pale, 'EdgeColor', 'none'); set(b(2), 'FaceColor', orange, 'EdgeColor', 'none'); set(b(3), 'FaceColor', navy, 'EdgeColor', 'none');
        lg = {'shared days, all', ['shared days, without ' extxt], clab};
    end
    set(ax2, 'XLim', [0.4 n + 0.6], 'XTick', 1:n, 'XTickLabel', lab, 'FontSize', 7.5, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
    ylabel(ax2, 'standard deviation (bp)', 'FontSize', 9, 'Color', ink); title(ax2, sprintf('Standard deviation, %s', stxt{p}), 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
    if p == 1, legend(ax2, lg, 'Location', 'northeast', 'Box', 'off', 'FontSize', 8); end
    try, set([ax ax2], 'GridColor', grey); catch, end
end
annotation(f, 'textbox', [0.01 0.91 0.98 0.08], 'String', ['Window surprises: on the day of an ECB decision and ' strrep(clab, 'baseline: ', 'with ')], ...
           'EdgeColor', 'none', 'FontSize', 12, 'FontWeight', 'bold', 'Color', navy, 'Interpreter', 'none');
end
