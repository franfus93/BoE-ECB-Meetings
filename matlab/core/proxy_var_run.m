function [R, out] = proxy_var_run(Y, ym, m, S)
% PROXY_VAR_RUN  Monthly VAR estimated by least squares and identified with an
% external instrument (Mertens and Ravn 2013; Stock and Watson 2018): responses
% to a shock of one standard deviation, bands, table and figure. Called by
% UK_BRAUN_VAR and EA_PROXY_VAR, which build the data and the instrument.
%
%   Y, ym  T-by-n monthly data and the months (100*year+month)
%   m      T-by-1 instrument (zero in the months without an event)
%   S      names, units (cell arrays), js (the variable that rises on impact),
%          lags, horizon, bands ('bootstrap' | 'robust'), levels, bootstrap_draws,
%          block_length, seed, shock (its name in the printed lines), name (of the
%          output files), title, foot (footnote, completed here with the first
%          stage and the bands), make_figure, show_figure, save_table
%
%   R      irf, lo, hi (one page per level), bounded, levels, names, units, h;
%          with the bootstrap also boot_lo, boot_hi, boot_median
%   out    F (first-stage robust F on the residuals of the first two variables),
%          strength, largest_month, largest_share, block_length, impact, B, residuals
%
% bands = 'bootstrap': moving-block bootstrap of the residuals and the instrument
% (Jentsch and Lunsford 2019); the bands are the bootstrap percentiles, moved so
% that the bootstrap median is on the estimate. bands = 'robust': Anderson-Rubin
% sets, horizon by horizon, for the response relative to the impact response of
% the variable js, given the estimated VAR dynamics.
P = mpf_setup();
S = set_defaults(S, struct('js', 1, 'lags', 12, 'horizon', 36, 'bands', 'bootstrap', 'levels', [68 90], 'bootstrap_draws', 1000, 'block_length', [], 'seed', 7, ...
    'shock', 'policy', 'name', 'proxy_var', 'title', '', 'foot', '', 'make_figure', true, 'show_figure', false, 'save_table', true));
if ~any(strcmp(S.bands, {'bootstrap', 'robust'})), error('proxy_var:bands', 'bands must be ''bootstrap'' or ''robust'''); end
if numel(S.levels) ~= 2 || any(S.levels <= 0 | S.levels >= 100), error('proxy_var:levels', 'levels must be two numbers between 0 and 100'); end
lev = sort(S.levels(:))'; names = S.names; units = S.units; js = S.js; ym = ym(:); m = m(:);
[T, n] = size(Y); p = S.lags; H = S.horizon;
if T - p < n * p + 10, error('proxy_var:sample', 'the sample is too short for %d lags', p); end

% ---- VAR by least squares ----
X = ones(T - p, 1);
for l = 1:p, X = [X, Y(p + 1 - l:T - l, :)]; end %#ok<AGROW>
B = X \ Y(p + 1:T, :); Ur = Y(p + 1:T, :) - X * B; Te = T - p; mr = m(p + 1:end); rym = ym(p + 1:end);
Ac = zeros(n * p); Ac(1:n, :) = B(2:end, :)';
if p > 1, Ac(n + 1:end, 1:n * (p - 1)) = eye(n * (p - 1)); end
fprintf('VAR: %d variables, %d lags, least squares, %d to %d (%d months of residuals)\n', n, p, ym(1), ym(end), Te);

% ---- identification: impact vector of a one-standard-deviation shock ----
mm = mr - mean(mr); s = Ur' * mm / Te; Sig = (Ur' * Ur) / Te;
if all(mm == 0), error('proxy_var:flat', 'the instrument is zero in every month of the sample'); end
d = s / sqrt(s' * (Sig \ s));
if d(js) < 0, d = -d; end
dl = d(js);

% ---- first stage ----
Fr = zeros(1, size(Ur, 2));               % one for each variable; the first two are the interest rates
for j = 1:size(Ur, 2)
    Xf = [ones(Te, 1), mr]; b = Xf \ Ur(:, j); e = Ur(:, j) - Xf * b; Vb = (Xf' * Xf) \ ((Xf .* e)' * (Xf .* e)) / (Xf' * Xf); Fr(j) = b(2) ^ 2 / Vb(2, 2);
end
yv = mm .* Ur(:, js); yb = mean(yv); Vyy = mean((yv - yb) .^ 2); strength = Te * yb ^ 2 / Vyy;
c2 = (yv - yb) .^ 2; [cmax, imax] = max(c2); share = cmax / sum(c2);
z = sqrt(2) * erfinv(lev / 100); cv = z .^ 2;
fprintf('first stage, robust F: %s residual %.1f, %s residual %.1f\n', names{1}, Fr(1), names{2}, Fr(2));
if js > 2, fprintf('first stage, robust F: %s residual %.1f\n', names{js}, Fr(js)); end
fprintf('the month that weighs most in the first stage: %d, with %.0f%% of the variance of the instrument times the %s residual\n', rym(imax), 100 * share, names{js});
if strcmp(S.bands, 'robust'), fprintf('strength of the instrument as the robust sets measure it: %.1f (the %g%% sets are bounded above %.1f, the %g%% sets above %.1f)\n', strength, lev(2), cv(2), lev(1), cv(1)); end
if share > 0.5, fprintf('  one month dominates: compare with zero_months = {''%d''}\n', rym(imax)); end

% ---- responses and bands ----
irf = zeros(H + 1, n); lo = nan(H + 1, n, 2); hi = lo; bounded = true(H + 1, n, 2); Pw = eye(n * p);
for h = 0:H
    Ch = Pw(1:n, 1:n); irf(h + 1, :) = (Ch * d)';
    if strcmp(S.bands, 'robust')              % sets for the response relative to the impact response of the sign variable
        Xc = Ur * Ch';
        for j = 1:n
            xj = dl * (mm .* Xc(:, j)); xb = mean(xj); Vxx = mean((xj - xb) .^ 2); Vxy = mean((xj - xb) .* (yv - yb));
            for k = 1:2
                [lo(h + 1, j, k), hi(h + 1, j, k), bounded(h + 1, j, k)] = ar_set(Te * yb ^ 2 - cv(k) * Vyy, 2 * (cv(k) * Vxy - Te * xb * yb), Te * xb ^ 2 - cv(k) * Vxx);
            end
        end
    end
    Pw = Ac * Pw;
end
bl = [];
if strcmp(S.bands, 'bootstrap')
    bl = S.block_length; if isempty(bl), bl = round(5.03 * Te ^ 0.25); end
    bl = max(1, min(bl, Te)); NB = S.bootstrap_draws;
    try, rng(S.seed); catch, rand('seed', S.seed); end %#ok<RAND>
    % centre the residuals and the instrument by their position in the block
    nst = Te - bl + 1; cu = zeros(bl, n); cm = zeros(bl, 1);
    for q = 1:bl, cu(q, :) = mean(Ur(q:q + nst - 1, :), 1); cm(q) = mean(mr(q:q + nst - 1)); end
    nblk = ceil(Te / bl); pos = repmat((1:bl)', nblk, 1); pos = pos(1:Te);
    D = zeros(H + 1, n, NB); c0 = B(1, :); Bl = B(2:end, :);
    for r = 1:NB
        st = floor(rand(nblk, 1) * nst) + 1; ix = bsxfun(@plus, st', (0:bl - 1)'); ix = ix(:); ix = ix(1:Te);
        us = Ur(ix, :) - cu(pos, :); msr = mr(ix) - cm(pos);
        Ys = zeros(T, n); Ys(1:p, :) = Y(1:p, :);
        for t = p + 1:T
            xr = reshape(Ys(t - 1:-1:t - p, :)', 1, []); Ys(t, :) = c0 + xr * Bl + us(t - p, :);
        end
        Xs = ones(Te, 1); for l = 1:p, Xs = [Xs, Ys(p + 1 - l:T - l, :)]; end %#ok<AGROW>
        Bs = Xs \ Ys(p + 1:T, :); Es = Ys(p + 1:T, :) - Xs * Bs;
        ss = Es' * (msr - mean(msr)) / Te; ds = ss / sqrt(ss' * (((Es' * Es) / Te) \ ss));
        if ds(js) < 0, ds = -ds; end
        As = zeros(n * p); As(1:n, :) = Bs(2:end, :)'; if p > 1, As(n + 1:end, 1:n * (p - 1)) = eye(n * (p - 1)); end
        v = [ds; zeros(n * (p - 1), 1)];
        for h = 0:H, D(h + 1, :, r) = v(1:n)'; v = As * v; end
    end
    D = sort(D, 3); bmed = (D(:, :, floor((NB + 1) / 2)) + D(:, :, ceil((NB + 1) / 2))) / 2; blo = lo; bhi = hi;
    for k = 1:2
        al = (1 - lev(k) / 100) / 2; i1 = max(1, floor(al * NB) + 1); i2 = min(NB, ceil((1 - al) * NB));
        blo(:, :, k) = D(:, :, i1); bhi(:, :, k) = D(:, :, i2);
        lo(:, :, k) = irf + blo(:, :, k) - bmed; hi(:, :, k) = irf + bhi(:, :, k) - bmed;      % the percentiles, moved so that the bootstrap median is on the estimate
    end
    fprintf('bands: moving-block bootstrap, %d draws, blocks of %d months; percentile bands moved so that the bootstrap median is on the estimate\n', NB, bl);
    fprintf('  impact response of %s: estimate %+.3f, bootstrap median %+.3f. The scaling to one standard deviation divides by a quantity that sampling noise\n  inflates, so the bootstrap responses are closer to zero than the estimate; R.boot_lo and R.boot_hi hold the percentiles as they come.\n', names{js}, irf(1, js), bmed(1, js));
end
nub = sum(sum(~bounded(:, :, 2)));
if nub > 0, fprintf('%d of the %d %g%% sets are unbounded: the instrument is too weak for them\n', nub, (H + 1) * n, lev(2)); end

% ---- summary ----
hs = unique(min([0 1 3 6 12 24 36], H));
fprintf('responses to a one-standard-deviation %s shock, with the %g%% band\n', S.shock, lev(2));
for j = 1:n
    fprintf('  %-18s (%s)', names{j}, units{j});
    for h = hs, fprintf('  m%d %+.3f [%+.3f, %+.3f]', h, irf(h + 1, j), lo(h + 1, j, 2), hi(h + 1, j, 2)); end
    fprintf('\n');
end

% ---- output ----
R.irf = irf; R.lo = lo; R.hi = hi; if strcmp(S.bands, 'bootstrap'), R.boot_lo = blo; R.boot_hi = bhi; R.boot_median = bmed; end
R.bounded = bounded; R.levels = lev; R.names = names; R.units = units; R.h = (0:H)';
out.name = S.name; out.ym = ym; out.Y = Y; out.instrument = m;
out.F = Fr; out.strength = strength; out.block_length = bl; out.largest_month = rym(imax); out.largest_share = share; out.impact = d; out.B = B; out.residuals = Ur;
if S.save_table
    file = fullfile(P.output, [S.name '_irf.csv']); fid = fopen(file, 'w');
    fprintf(fid, 'variable,unit,month,response,lo%g,hi%g,lo%g,hi%g\n', lev(1), lev(1), lev(2), lev(2));
    for j = 1:n, for h = 0:H
        fprintf(fid, '%s,%s,%d,%.6f,%.6f,%.6f,%.6f,%.6f\n', names{j}, units{j}, h, irf(h + 1, j), lo(h + 1, j, 1), hi(h + 1, j, 1), lo(h + 1, j, 2), hi(h + 1, j, 2));
    end, end
    fclose(fid); fprintf('saved %s\n', file);
end
if S.make_figure || S.show_figure
    if strcmp(S.bands, 'robust'), bt = sprintf('Shaded: %g%% and %g%% weak-instrument-robust sets for the response relative to the impact response of %s (Anderson-Rubin inversion at each horizon, given the estimated VAR dynamics); a set that leaves the panel is cut at its edge.', lev(1), lev(2), names{js});
    else, bt = sprintf('Shaded: %g%% and %g%% bands from a moving-block bootstrap of the residuals and the instrument (%d draws, blocks of %d months): bootstrap percentiles, moved so that the bootstrap median is on the estimate.', lev(1), lev(2), S.bootstrap_draws, bl); end
    foot = sprintf('%s First-stage robust F on the %s residual: %.1f. %s', S.foot, names{js}, Fr(js), bt);
    draw_figure(irf, lo, hi, names, units, H, S.title, foot, fullfile(P.figures, [S.name '_irf.png']), S.make_figure, S.show_figure);
end
end

% ------------------------------------------------------------------------------
function [l, u, b] = ar_set(a, b2, g)
% Solution set of a*x^2 + b2*x + g <= 0: an interval when a > 0 (the covariance in
% the denominator is different from zero at this level), unbounded otherwise.
tol = 1e-12;
if a > tol
    b = true; disc = b2 ^ 2 - 4 * a * g;
    if disc <= 0, l = -b2 / (2 * a); u = l;          % a point: the variable the sets are normalised on, on impact
    else, sq = sqrt(disc); l = (-b2 - sq) / (2 * a); u = (-b2 + sq) / (2 * a); end
else
    b = false; l = -Inf; u = Inf;
end
end

function draw_figure(irf, lo, hi, names, units, H, ttl, foot, outfile, save, show)
% one panel per variable, the response with its two bands
if save
    W = 13.6; Hh = 7.6;
    f = figure('visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0 0 W Hh], 'PaperUnits', 'inches', 'PaperPosition', [0 0 W Hh], 'PaperSize', [W Hh]);
    draw(f, irf, lo, hi, names, units, H, ttl, foot, W, Hh);
    print(f, outfile, '-dpng', '-r130'); close(f); fprintf('saved %s\n', outfile);
end
if show
    f = figure('Color', 'w', 'Name', ttl, 'NumberTitle', 'off', 'Units', 'normalized', 'OuterPosition', [0.04 0.06 0.92 0.9]);
    drawnow; set(f, 'Units', 'inches'); pos = get(f, 'Position');
    draw(f, irf, lo, hi, names, units, H, ttl, '', pos(3), pos(4)); drawnow;
end
end

function draw(f, irf, lo, hi, names, units, H, ttl, foot, W, Hh)
n = numel(names); nc = 4; nr = ceil(n / nc); footfrac = 0;
if ~isempty(foot)
    foot = wrap_text(foot, floor(17 * W)); nl = numel(strfind(foot, sprintf('\n'))) + 1; footfrac = (nl * 7.5 * 1.3 / 72 + 0.05) / Hh;
end
ink = hex2rgb('#333333'); mute = hex2rgb('#777777'); c = hex2rgb('#17365d'); hz = 0:H;
left = 0.6 / W; right = 0.15 / W; gapx = 0.55 / W; aw = (1 - left - right - gapx * (nc - 1)) / nc;
top = 0.75 / Hh; bot = footfrac + 0.5 / Hh; gapy = 0.65 / Hh; ah = (1 - top - bot - gapy * (nr - 1)) / nr;
for j = 1:n
    r = ceil(j / nc); cc = j - (r - 1) * nc;
    ax = axes('Parent', f, 'Position', [left + (cc - 1) * (aw + gapx), 1 - top - r * ah - (r - 1) * gapy, aw, ah]); hold(ax, 'on');
    y = irf(:, j)'; l1 = lo(:, j, 1)'; h1 = hi(:, j, 1)'; l2 = lo(:, j, 2)'; h2 = hi(:, j, 2)';
    % limits of the panel: the response and the wider band where it is finite, at most three times the range of the response beyond it
    rg = max(max(y) - min(y), 1e-6); v = [y, l2(isfinite(l2)), h2(isfinite(h2))];
    yl = [max(min(v), min(y) - 3 * rg), min(max(v), max(y) + 3 * rg)]; yl = yl + [-0.08 0.08] * (yl(2) - yl(1));
    cl = @(x) min(max(x, yl(1)), yl(2));
    fill(ax, [hz fliplr(hz)], [cl(l2) fliplr(cl(h2))], c, 'FaceAlpha', 0.12, 'EdgeColor', 'none');
    fill(ax, [hz fliplr(hz)], [cl(l1) fliplr(cl(h1))], c, 'FaceAlpha', 0.24, 'EdgeColor', 'none');
    plot(ax, hz, y, '-', 'Color', c, 'LineWidth', 1.8); plot(ax, [0 H], [0 0], '-', 'Color', mute, 'LineWidth', 0.6);
    set(ax, 'XLim', [0 H], 'XTick', 0:12:H, 'YLim', yl, 'Box', 'off', 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, 'TickDir', 'out');
    set(ax, 'YGrid', 'on'); try, set(ax, 'GridAlpha', 0.18); catch, end
    text(0, 1.03, sprintf('%s (%s)', names{j}, units{j}), 'Parent', ax, 'Units', 'normalized', 'HorizontalAlignment', 'left', 'VerticalAlignment', 'bottom', 'FontSize', 9.5, 'Color', ink, 'Interpreter', 'none');
    if j + nc > n, xlabel(ax, 'months', 'Color', ink, 'FontSize', 8.5); end
end
annotation(f, 'textbox', [0.005 1 - 0.38 / Hh 0.99 0.33 / Hh], 'String', ttl, 'EdgeColor', 'none', 'FontSize', 12, 'Color', c, 'FontWeight', 'bold', ...
           'HorizontalAlignment', 'left', 'VerticalAlignment', 'top', 'Interpreter', 'none');
if ~isempty(foot)
    annotation(f, 'textbox', [0.005 0.002 0.99 footfrac], 'String', foot, 'EdgeColor', 'none', 'FontSize', 7.5, 'Color', mute, ...
               'HorizontalAlignment', 'left', 'VerticalAlignment', 'bottom', 'Interpreter', 'none');
end
end
