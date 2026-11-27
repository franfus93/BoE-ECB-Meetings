function S = uk_fed_order(opt)
% UK_FED_ORDER  The order of the MPC, ECB and Fed decisions: does a decision of
% the Fed, like one of the ECB, shortly before the MPC change the Bank of England
% surprise?
%
%   S = uk_fed_order(opt), with the fields of OPT (defaults in brackets)
%   first_year, last_year   MPC announcements used [1997, 2019]
%   near         days: a decision of the other bank at most this many days before
%                the MPC counts as recent [10]
%   fed_rate     US-MPD column of the Fed surprise in check 3 ['ED4']
%   make_figure [true], show_figure [true], save_table [true]
%
% The FOMC statement comes after the London close (about 19:00 London), so a
% statement on the day before precedes the MPC announcement by about 17 hours,
% and one on the same day follows it.
% 1. Mean absolute target factor and fourth future by the last FOMC statement
%    (the day before; 2 to NEAR days before; none), for the meetings at which
%    Bank Rate changed and for the others; and a regression on the meetings with
%    a change, with the ECB order and sub-period dummies.
% 2. Two-way split, ECB order by Fed order: number of announcements, mean
%    absolute target factor, share of events with rates and stocks moving the
%    same way in the window, response of the FTSE All-Share to 10 bp.
% 3. UK rates after the Fed: change of the 1-year gilt yield from the London
%    close before the FOMC statement to the next London close, on the Fed
%    surprise, when that next day is an MPC day and when it is not.
%
%   S   .size, .reg, .twoway, .uk_on_fed; .dates with the groups for the
%       only_dates option of UK_BRAUN_VAR: after_fed, no_fed, after_both,
%       after_ecb_only, after_fed_only, after_neither, shared_after_fed,
%       shared_no_fed, after_any (not shared, after at least one)
% Output: results/figures/uk_fed_order.png and results/output/uk_fed_order.csv.
% FOMC dates: the Statements sheet of the US-MPD. ECB dates: the EA-MPD.
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('first_year', 1997, 'last_year', 2019, 'near', 10, 'fed_rate', 'ED4', 'make_figure', true, 'show_figure', true, 'save_table', true));
E = uk_mpd(P); dd = E.dd(:); mpc = E.isMPC(:) & dd < datenum(2099, 1, 1); dv = datevec(dd); y = dv(:, 1);
tb = 100 * E.T(:); f4 = 100 * E.col('FSScm4'); f4 = f4(:); f1 = 100 * E.col('FSScm1'); f1 = f1(:); fs = E.col('.FTAS'); fs = fs(:);
F = read_mpd_sheet(fullfile(P.raw, 'dl_us', 'USMPD.xlsx'), 'Statements', 'Date'); fd = sort(F.dn(:));
A = read_mpd_sheet(fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'), 'Monetary Event Window', 'date'); ed = sort(A.dn(:));
sF = arrayfun(@(t) t - max([fd(fd < t); -Inf]), dd);          % days since the last FOMC statement before the day
sE = arrayfun(@(t) t - max([ed(ed <= t); -Inf]), dd);         % days since the last ECB decision (0 = same day)
U = read_ukmd(fullfile(P.data, 'UKMD', 'UKMD_March_2026', 'raw_uk_md.csv')); br = U.get('BANK_RATE'); dbr = [NaN; diff(br(:))];
[tf, loc] = ismember(100 * y + dv(:, 2), U.ym(:)); boe = zeros(numel(dd), 1); boe(tf) = 100 * dbr(loc(tf)); boe(~isfinite(boe)) = 0; mv = boe ~= 0;
nr = opt.near; g = mpc & y >= opt.first_year & y <= opt.last_year & isfinite(tb) & isfinite(f4); ptxt = sprintf('%d-%d', opt.first_year, opt.last_year);
fn = sF <= nr; en = sE >= 1 & sE <= nr; sh = sE == 0; ef = sE > nr;
S.dates = struct('after_fed', dd(mpc & fn), 'no_fed', dd(mpc & ~fn), 'after_both', dd(mpc & en & fn), 'after_ecb_only', dd(mpc & en & ~fn), 'after_fed_only', dd(mpc & ef & fn), ...
                 'after_neither', dd(mpc & ef & ~fn), 'shared_after_fed', dd(mpc & sh & fn), 'shared_no_fed', dd(mpc & sh & ~fn), 'after_any', dd(mpc & ~sh & (en | fn)));

% ---- 1. size of the surprise by the last FOMC statement ----
FG = {'Fed the day before', sF == 1; sprintf('Fed 2-%d days before', nr), sF >= 2 & sF <= nr; sprintf('no Fed in the %d days before', nr), sF > nr};
S.size = struct('group', {}, 'n_change', {}, 'target_change', {}, 'future4_change', {}, 'n_hold', {}, 'target_hold', {}, 'future4_hold', {});
fprintf('\n1. Mean absolute surprise (bp) by the last FOMC statement, MPC announcements %s\n   %-30s | %-32s | %-32s\n   %-30s | %4s %12s %12s | %4s %12s %12s\n', ...
        ptxt, '', 'Bank Rate changed', 'Bank Rate held', 'last FOMC statement', 'n', 'target', 'future 4', 'n', 'target', 'future 4');
for c = 1:3
    a = g & FG{c, 2} & mv; h = g & FG{c, 2} & ~mv;
    S.size(end + 1) = struct('group', FG{c, 1}, 'n_change', sum(a), 'target_change', mean(abs(tb(a))), 'future4_change', mean(abs(f4(a))), 'n_hold', sum(h), 'target_hold', mean(abs(tb(h))), 'future4_hold', mean(abs(f4(h))));
    r = S.size(end); fprintf('   %-30s | %4d %12.2f %12.2f | %4d %12.2f %12.2f\n', r.group, r.n_change, r.target_change, r.future4_change, r.n_hold, r.target_hold, r.future4_hold);
end
ok = g & mv; D3 = double([y(ok) >= 2001 & y(ok) <= 2007, y(ok) >= 2008 & y(ok) <= 2014, y(ok) >= 2015]); X = [ones(sum(ok), 1), double(fn(ok)), double(sh(ok)), double(ef(ok)), D3];
[b1, s1] = ols_hc(abs(tb(ok)), X); [b2, s2] = ols_hc(abs(f4(ok)), X); S.reg = struct('n', sum(ok), 'target', [b1(2:4), s1(2:4)], 'future4', [b2(2:4), s2(2:4)]);
fprintf('   Meetings with a change of Bank Rate (%d), with sub-period dummies; against an ECB decision 1-%d days before and no Fed (robust standard errors):\n', sum(ok), nr);
fprintf('     target factor:  Fed within %d days %+.2f bp (%.2f);  ECB the same day %+.2f bp (%.2f);  no recent ECB %+.2f bp (%.2f)\n', nr, b1(2), s1(2), b1(3), s1(3), b1(4), s1(4));
fprintf('     fourth future:  Fed within %d days %+.2f bp (%.2f);  ECB the same day %+.2f bp (%.2f);  no recent ECB %+.2f bp (%.2f)\n', nr, b2(2), s2(2), b2(3), s2(3), b2(4), s2(4));

% ---- 2. two-way split ----
EG = {'ECB the same day', sh; sprintf('ECB 1-%d days before', nr), en; 'no recent ECB', ef}; FN = {sprintf('Fed within %d days', nr), fn; 'no Fed', ~fn};
S.twoway = struct('ecb', {}, 'fed', {}, 'n', {}, 'n_change', {}, 'target', {}, 'target_change', {}, 'same_sign', {}, 'n_sign', {}, 'ftse', {}, 'ftse_se', {});
fprintf('\n2. ECB order by Fed order, %s\n   %-22s %-20s %4s %8s %12s %12s %16s %16s\n', ptxt, 'ECB', 'Fed', 'n', 'changes', 'mean |target|', 'at changes', 'same way', 'FTSE per 10 bp');
for e = 1:3
    for q = 1:2
        k = g & EG{e, 2} & FN{q, 2}; ks = k & isfinite(f1) & isfinite(fs) & f1 ~= 0 & fs ~= 0; [b, se] = ols_hc(fs(ks), [ones(sum(ks), 1), f1(ks) / 10]);
        S.twoway(end + 1) = struct('ecb', EG{e, 1}, 'fed', FN{q, 1}, 'n', sum(k), 'n_change', sum(k & mv), 'target', mean(abs(tb(k))), 'target_change', mean(abs(tb(k & mv))), ...
                                   'same_sign', mean(sign(f1(ks)) == sign(fs(ks))), 'n_sign', sum(ks), 'ftse', b(2), 'ftse_se', se(2));
        r = S.twoway(end); fprintf('   %-22s %-20s %4d %8d %12.2f %12.2f %9.0f%% of %2d %+9.2f (%.2f)\n', r.ecb, r.fed, r.n, r.n_change, r.target, r.target_change, 100 * r.same_sign, r.n_sign, r.ftse, r.ftse_se);
    end
end

% ---- 3. UK rates after the Fed ----
Ty = read_table_csv(fullfile(P.data, 'derived', 'uk_yc_short_daily.csv')); [ky, vy] = tseries(Ty, 'gs1.0'); [ky, o] = sort(ky); vy = vy(o);
fy = datevec(fd); gf = fy(:, 1) >= opt.first_year & fy(:, 1) <= opt.last_year; nxt = nan(numel(fd), 1); nd = nan(numel(fd), 1);
for i = 1:numel(fd)
    j = find(ky > fd(i), 1); j0 = find(ky <= fd(i), 1, 'last'); if ~isempty(j) && ~isempty(j0) && ky(j) - fd(i) <= 4, nxt(i) = 100 * (vy(j) - vy(j0)); nd(i) = ky(j); end
end
v = F.v(opt.fed_rate); v = 100 * v(:); if all(~isfinite(v)), error('uk_fed_order:rate', 'no column %s in the Statements sheet of the US-MPD', opt.fed_rate); end
nm = ismember(nd, dd(mpc)); G3 = {'the next London day is not an MPC day', ~nm; 'the next London day is an MPC day', nm};
fprintf('\n3. UK 1-year gilt from the London close before the FOMC statement to the next close, on the Fed surprise (%s), per bp, %s\n', opt.fed_rate, ptxt);
S.uk_on_fed = struct('group', {}, 'b', {}, 'se', {}, 'r2', {}, 'n', {});
for q = 1:2
    ok = gf & G3{q, 2} & isfinite(nxt) & isfinite(v); [b, se, e] = ols_hc(nxt(ok), [ones(sum(ok), 1), v(ok)]); r2 = 1 - sum(e .^ 2) / sum((nxt(ok) - mean(nxt(ok))) .^ 2);
    S.uk_on_fed(end + 1) = struct('group', G3{q, 1}, 'b', b(2), 'se', se(2), 'r2', r2, 'n', sum(ok)); fprintf('   %-40s %+.2f (%.2f)  R2 %.2f  n=%d\n', G3{q, 1}, b(2), se(2), r2, sum(ok));
end

if opt.save_table
    f = fullfile(P.output, 'uk_fed_order.csv'); fid = fopen(f, 'w'); fprintf(fid, 'table,group,n,value_1,value_2\n');
    for r = S.size, fprintf(fid, 'mean abs (target; future 4) when Bank Rate changed,"%s",%d,%.4f,%.4f\nmean abs (target; future 4) when Bank Rate held,"%s",%d,%.4f,%.4f\n', r.group, r.n_change, r.target_change, r.future4_change, r.group, r.n_hold, r.target_hold, r.future4_hold); end
    for r = S.twoway, fprintf(fid, 'two-way: mean abs target (all; at changes),"%s / %s",%d,%.4f,%.4f\ntwo-way: stocks (share same way; FTSE per 10 bp),"%s / %s",%d,%.4f,%.4f\n', r.ecb, r.fed, r.n, r.target, r.target_change, r.ecb, r.fed, r.n_sign, r.same_sign, r.ftse); end
    for r = S.uk_on_fed, fprintf(fid, 'UK 1-year gilt on the Fed surprise (b; se),"%s",%d,%.4f,%.4f\n', r.group, r.n, r.b, r.se); end
    fclose(fid); fprintf('wrote %s\n', f);
end
if opt.make_figure
    W = 13.6; Hh = 4.8; f = figure('visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0 0 W Hh], 'PaperUnits', 'inches', 'PaperPosition', [0 0 W Hh], 'PaperSize', [W Hh]);
    draw(f, S, ptxt, opt); out = fullfile(P.figures, 'uk_fed_order.png'); print(f, out, '-dpng', '-r130'); close(f); fprintf('saved %s\n', out);
end
if opt.show_figure
    f = figure('Color', 'w', 'Name', 'Order of the MPC, ECB and Fed decisions', 'NumberTitle', 'off', 'Units', 'normalized', 'OuterPosition', [0.04 0.25 0.92 0.55]); draw(f, S, ptxt, opt); drawnow;
end
end

function draw(f, S, ptxt, opt)
navy = hex2rgb('#17365d'); orange = hex2rgb('#d95319'); ink = hex2rgb('#333333'); grey = hex2rgb('#b9c2ce');
t = S.twoway; M = reshape([t.target_change], 2, 3)'; N = reshape([t.n_change], 2, 3)'; lab = unique({t.ecb}, 'stable');
ax = axes('Parent', f, 'Position', [0.06 0.14 0.50 0.64]); hold(ax, 'on');
b = bar(ax, 1:3, M, 'BarWidth', 0.8); set(b(1), 'FaceColor', orange, 'EdgeColor', 'none'); set(b(2), 'FaceColor', navy, 'EdgeColor', 'none');
for e = 1:3, for q = 1:2, text(e + (q - 1.5) * 0.29, M(e, q) + 0.25, sprintf('%d', N(e, q)), 'Parent', ax, 'HorizontalAlignment', 'center', 'FontSize', 8, 'Color', ink); end, end
set(ax, 'XLim', [0.4 3.6], 'XTick', 1:3, 'XTickLabel', lab, 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
ylabel(ax, 'mean absolute target factor (bp)', 'FontSize', 9, 'Color', ink); legend(ax, {t(1).fed, t(2).fed}, 'Location', 'north', 'Box', 'off', 'FontSize', 8.5);
title(ax, sprintf('a. Meetings at which Bank Rate changed, %s, by the ECB and the Fed before (number of meetings)', ptxt), 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
u = S.uk_on_fed; ax2 = axes('Parent', f, 'Position', [0.66 0.14 0.31 0.64]); hold(ax2, 'on');
for q = 1:2, plot(ax2, [q q], u(q).b + 1.96 * u(q).se * [-1 1], '-', 'Color', navy, 'LineWidth', 1.6); plot(ax2, q, u(q).b, 'o', 'Color', navy, 'MarkerFaceColor', navy, 'MarkerSize', 6); end
plot(ax2, [0.4 2.6], [0 0], '-', 'Color', grey);
set(ax2, 'XLim', [0.4 2.6], 'XTick', 1:2, 'XTickLabel', {sprintf('next day not an MPC day (%d)', u(1).n), sprintf('next day an MPC day (%d)', u(2).n)}, 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
ylabel(ax2, sprintf('bp per bp of the Fed surprise (%s)', opt.fed_rate), 'FontSize', 9, 'Color', ink);
title(ax2, 'b. UK 1-year gilt after an FOMC statement (95% interval)', 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
annotation(f, 'textbox', [0.01 0.89 0.98 0.09], 'String', 'The Bank of England after the Fed and the ECB: size of the surprise and UK rates', 'EdgeColor', 'none', 'FontSize', 12, 'FontWeight', 'bold', 'Color', navy, 'Interpreter', 'none');
try, set([ax ax2], 'GridColor', grey); catch, end
end
