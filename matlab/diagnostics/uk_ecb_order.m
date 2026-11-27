function S = uk_ecb_order(opt)
% UK_ECB_ORDER  Why are the Bank of England surprises larger on the days shared
% with the ECB? A test of the order of the two decisions: on a shared day the MPC
% announces first (12:00 against 12:45 London); on most other days of 1999-2014
% the ECB had decided a week earlier.
%
%   S = uk_ecb_order(opt), with the fields of OPT (defaults in brackets)
%   first_year, last_year   MPC announcements used [1999, 2019]
%   period       [first last]: years of the second block of each table and of
%                the regressions [2001 2014]
%   date_events  events that enter the groups of dates returned for UK_BRAUN_VAR:
%                'decisions', the MPC announcements; 'all', also the press
%                conferences, classified by their own date in the same way. The
%                printed statistics are always on the MPC announcements ['decisions']
%   near         days: an ECB decision at most this many days before the MPC
%                counts as recent [10]
%   make_figure [true], show_figure [true], save_table [true]
%
% 1. Mean absolute target factor and fourth short-sterling future by the time
%    since the last ECB decision (same day; 1 to NEAR days before; longer), for
%    the meetings at which Bank Rate changed and for the others; and a regression
%    on the meetings with a change.
% 2. Joint moves: shared days on which both banks changed rates in the same
%    direction, against the other shared days with a change of Bank Rate.
% 3. Do UK rates respond to the ECB? One-day change of the 1-year gilt yield on
%    the ECB surprise (2-year Bund, monetary event window of the EA-MPD) on the
%    ECB days without an MPC announcement and on the shared days.
% 4. Inflation Report months (February, May, August, November).
% 5. The mirror image for the ECB: mean absolute ECB surprise (3-month OIS in the
%    release window, 2-year Bund in the event window) on shared days, when the
%    MPC had announced 1 to NEAR days before, and when the ECB spoke first.
% 6. How stock prices read the surprise in the window, by the order: the share of
%    events with rates and stocks moving the same way and the response of the
%    FTSE All-Share (Stoxx 50 for the ECB release window) to a surprise of 10 bp.
% If a component common to the two banks is revealed by whoever speaks first,
% the second speaker's surprise is smaller (1, 5) and moves the other country's
% rates less (3).
%
%   S   .order (table 1), .reg, .joint, .uk_on_ecb, .ir, .ecb_size, .stocks; .joint_dates,
%       .near_dates, .far_dates (datenum: other days with an ECB decision at most
%       NEAR days before, and with none), .same_week_dates, .other_week_dates (an ECB
%       decision in the same calendar week, or not), .mpc_first_month_dates,
%       .ecb_first_month_dates, .no_ecb_month_dates (within the calendar month: the
%       MPC before the ECB, the ECB earlier, no ECB decision), .no_ecb_earlier_dates
%       (no ECB decision earlier in the month and none the same day: the two
%       groups MPC before the ECB and no ECB decision together),
%       .ecb_earlier_or_same_dates, for the only_dates option of UK_BRAUN_VAR
% Output: results/figures/uk_ecb_order.png and results/output/uk_ecb_order.csv.
% Bank Rate changes: months in which Bank Rate of the UK-MD changed. ECB rate
% changes: ECB_RATE_CHANGES.
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('first_year', 1999, 'last_year', 2019, 'period', [2001 2014], 'near', 10, 'date_events', 'decisions', 'make_figure', true, 'show_figure', true, 'save_table', true));
if ~any(strcmp(opt.date_events, {'decisions', 'all'})), error('uk_ecb_order:events', 'date_events must be ''decisions'' or ''all'''); end
E = uk_mpd(P); dd = E.dd(:); dv = datevec(dd); y = dv(:, 1); mpc = E.isMPC(:); tb = 100 * E.T(:); f4 = 100 * E.col('FSScm4'); f4 = f4(:);
xl = fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'); Ae = read_mpd_sheet(xl, 'Monetary Event Window', 'date'); edn = sort(Ae.dn(:)); ecb = ismember(dd, edn);
U = read_ukmd(fullfile(P.data, 'UKMD', 'UKMD_March_2026', 'raw_uk_md.csv')); br = U.get('BANK_RATE'); dbr = [NaN; diff(br(:))];
[tf, loc] = ismember(100 * y + dv(:, 2), U.ym(:)); boe = zeros(numel(dd), 1); boe(tf) = 100 * dbr(loc(tf)); boe(~isfinite(boe)) = 0; mv = boe ~= 0;
[rd, rb] = ecb_rate_changes(); eact = zeros(numel(dd), 1); [tf, loc] = ismember(dd, rd); eact(tf) = rb(loc(tf));
since = arrayfun(@(t) t - max([edn(edn <= t); -Inf]), dd);            % days since the last ECB decision (Inf before the first)
g = mpc & y >= opt.first_year & y <= opt.last_year & isfinite(tb) & isfinite(f4); gp = g & y >= opt.period(1) & y <= opt.period(2);
nr = opt.near; C = {'same day (MPC first)', since == 0; sprintf('ECB 1-%d days before', nr), since >= 1 & since <= nr; sprintf('ECB more than %d days before', nr), since > nr};
Sm = {sprintf('%d-%d', opt.first_year, opt.last_year), g; sprintf('%d-%d', opt.period(1), opt.period(2)), gp};
S.order = struct('sample', {}, 'group', {}, 'n', {}, 'n_change', {}, 'target_change', {}, 'future4_change', {}, 'n_hold', {}, 'target_hold', {}, 'future4_hold', {});
fprintf('\n1. Mean absolute surprise (bp) by the time since the last ECB decision\n');
fprintf('   %-10s %-30s | %-32s | %-32s\n', '', '', 'Bank Rate changed', 'Bank Rate held');
fprintf('   %-10s %-30s | %4s %12s %12s | %4s %12s %12s\n', 'years', 'last ECB decision', 'n', 'target', 'future 4', 'n', 'target', 'future 4');
for s = 1:2
    for c = 1:3
        a = Sm{s, 2} & C{c, 2} & mv; h = Sm{s, 2} & C{c, 2} & ~mv;
        r = struct('sample', Sm{s, 1}, 'group', C{c, 1}, 'n', sum(a | h), 'n_change', sum(a), 'target_change', mean(abs(tb(a))), 'future4_change', mean(abs(f4(a))), ...
                   'n_hold', sum(h), 'target_hold', mean(abs(tb(h))), 'future4_hold', mean(abs(f4(h)))); S.order(end + 1) = r;
        fprintf('   %-10s %-30s | %4d %12.2f %12.2f | %4d %12.2f %12.2f\n', r.sample, r.group, r.n_change, r.target_change, r.future4_change, r.n_hold, r.target_hold, r.future4_hold);
    end
end
ok = gp & mv; X = [ones(sum(ok), 1), double(since(ok) == 0), double(since(ok) > nr)];
[b1, s1] = ols_hc(abs(tb(ok)), X); [b2, s2] = ols_hc(abs(f4(ok)), X); S.reg = struct('n', sum(ok), 'target', [b1(2:3), s1(2:3)], 'future4', [b2(2:3), s2(2:3)]);
fprintf('   Meetings with a change of Bank Rate, %s (%d), against those with an ECB decision 1-%d days before (robust standard errors):\n', Sm{2, 1}, sum(ok), nr);
fprintf('     target factor:  same day %+.2f bp (%.2f), t = %.1f;  no recent ECB decision %+.2f bp (%.2f)\n', b1(2), s1(2), b1(2) / s1(2), b1(3), s1(3));
fprintf('     fourth future:  same day %+.2f bp (%.2f), t = %.1f;  no recent ECB decision %+.2f bp (%.2f)\n', b2(2), s2(2), b2(2) / s2(2), b2(3), s2(3));

% ---- 2. joint moves ----
joint = g & ecb & mv & sign(eact) == sign(boe); alone = g & ecb & mv & eact == 0; opp = g & ecb & mv & eact ~= 0 & ~joint;
S.joint = struct('n_joint', sum(joint), 'target_joint', mean(abs(tb(joint))), 'n_alone', sum(alone), 'target_alone', mean(abs(tb(alone))), 'n_opposite', sum(opp));
evs = mpc; if strcmp(opt.date_events, 'all'), evs = dd < datenum(2099, 1, 1); end      % events that enter the groups of dates
S.joint_dates = dd(mpc & ecb & mv & sign(eact) == sign(boe)); S.near_dates = dd(evs & ~ecb & since >= 1 & since <= nr); S.far_dates = dd(evs & ~ecb & since > nr);
monday = @(d) d - mod(weekday(d) - 2, 7); samewk = ismember(monday(dd), monday(edn));          % an ECB decision in the same calendar week (Monday to Sunday)
S.same_week_dates = dd(evs & samewk); S.other_week_dates = dd(evs & ~samewk);
% order within the calendar month: an ECB decision earlier in the month, later in the month only (the MPC first), or none
edv = datevec(edn); eym = 100 * edv(:, 1) + edv(:, 2); uym = 100 * y + dv(:, 2);
ecb_earlier = arrayfun(@(i) any(eym == uym(i) & edn < dd(i)), (1:numel(dd))'); ecb_later = arrayfun(@(i) any(eym == uym(i) & edn > dd(i)), (1:numel(dd))');
mfirst = ~ecb_earlier & ~ecb & ecb_later; efirst = ecb_earlier & ~ecb; noecb = ~ismember(uym, eym);
S.mpc_first_month_dates = dd(evs & mfirst); S.ecb_first_month_dates = dd(evs & efirst); S.no_ecb_month_dates = dd(evs & noecb);
S.no_ecb_earlier_dates = dd(evs & ~ecb_earlier & ~ecb); S.ecb_earlier_or_same_dates = dd(evs & (ecb_earlier | ecb));     % the ECB has not yet decided that month, and the rest
fprintf('   by calendar month, %s: the MPC before the ECB %d; the same day %d; the ECB earlier in the month %d; no ECB decision that month %d\n', Sm{1, 1}, sum(g & mfirst), sum(g & ecb), sum(g & efirst), sum(g & noecb));
fprintf('     mean absolute target factor (bp): the MPC before the ECB %.2f; the same day %.2f; the ECB earlier %.2f; no ECB that month %.2f\n', mean(abs(tb(g & mfirst))), mean(abs(tb(g & ecb))), mean(abs(tb(g & efirst))), mean(abs(tb(g & noecb))));
fprintf('   by calendar week, %s: ECB decision the same week %d (the same day %d, another day %d); no ECB decision that week %d\n', Sm{1, 1}, sum(g & samewk), sum(g & ecb), sum(g & samewk & ~ecb), sum(g & ~samewk));
fprintf('\n2. Shared days with a change of Bank Rate, %s: %d\n', Sm{1, 1}, sum(g & ecb & mv));
fprintf('   the ECB changed rates the same way on %d: mean absolute target factor %.2f bp; the ECB did not change rates on %d: %.2f bp; opposite ways on %d\n', ...
        sum(joint), S.joint.target_joint, sum(alone), S.joint.target_alone, sum(opp));
fprintf('   joint moves: %s\n', strjoin(cellstr(datestr(dd(joint), 'dd mmm yyyy'))', ', '));

% ---- 3. UK rates on ECB days ----
Ty = read_table_csv(fullfile(P.data, 'derived', 'uk_yc_short_daily.csv')); [ky, vy] = tseries(Ty, 'gs1.0');
ed = edn(edn >= datenum(opt.first_year, 1, 1) & edn <= datenum(opt.last_year, 12, 31)); uk = daily_change(ky, vy, ed, 5, 100);
v2 = Ae.v('DE2Y'); v2 = v2(:); [~, l2] = ismember(ed, Ae.dn(:)); e2 = v2(l2); mpcd = dd(mpc); only = ~ismember(ed, mpcd);
mpcs = sort(mpcd(mpcd < datenum(2099, 1, 1))); sinceM = arrayfun(@(t) t - max([mpcs(mpcs < t); -Inf]), ed);   % days since the last MPC announcement
edv = datevec(ed); inp = edv(:, 1) >= opt.period(1) & edv(:, 1) <= opt.period(2);
G3 = {['ECB days without an MPC announcement, ' Sm{1, 1}], only; sprintf('  of which the ECB spoke first (no MPC in the %d days before)', nr), only & sinceM > nr; ...
      sprintf('  of which the MPC had announced 1-%d days before', nr), only & sinceM <= nr; ['shared days, ' Sm{1, 1}], ~only; ...
      ['ECB days without an MPC announcement, ' Sm{2, 1}], only & inp; ['shared days, ' Sm{2, 1}], ~only & inp};
fprintf('\n3. One-day change of the UK 1-year gilt yield on the ECB surprise (2-year Bund in the ECB event window), per bp\n');
S.uk_on_ecb = struct('group', {}, 'b', {}, 'se', {}, 'r2', {}, 'n', {});
for q = 1:size(G3, 1)
    ok = G3{q, 2} & isfinite(uk) & isfinite(e2); [b, se, e] = ols_hc(uk(ok), [ones(sum(ok), 1), e2(ok)]); r2 = 1 - sum(e .^ 2) / sum((uk(ok) - mean(uk(ok))) .^ 2);
    S.uk_on_ecb(end + 1) = struct('group', G3{q, 1}, 'b', b(2), 'se', se(2), 'r2', r2, 'n', sum(ok));
    fprintf('   %-62s %+.2f (%.2f)  R2 %.2f  n=%d\n', G3{q, 1}, b(2), se(2), r2, sum(ok));
end

% ---- 4. Inflation Report months ----
ir = ismember(dv(:, 2), [2 5 8 11]); S.ir = struct('group', {}, 'n', {}, 'n_change', {}, 'target', {}, 'target_change', {});
fprintf('\n4. Inflation Report months (February, May, August, November), %s: %.0f%% of the shared days, %.0f%% of the other days\n', Sm{1, 1}, 100 * mean(ir(g & ecb)), 100 * mean(ir(g & ~ecb)));
G4 = {'Inflation Report month, shared', g & ir & ecb; 'Inflation Report month, other', g & ir & ~ecb; 'other month, shared', g & ~ir & ecb; 'other month, other', g & ~ir & ~ecb};
for q = 1:4
    k = G4{q, 2}; S.ir(end + 1) = struct('group', G4{q, 1}, 'n', sum(k), 'n_change', sum(k & mv), 'target', mean(abs(tb(k))), 'target_change', mean(abs(tb(k & mv))));
    fprintf('   %-32s n=%3d, Bank Rate changed %2d | mean absolute target factor %.2f bp (%.2f when Bank Rate changed)\n', G4{q, 1}, sum(k), sum(k & mv), S.ir(end).target, S.ir(end).target_change);
end

% ---- 5. the mirror image: the size of the ECB surprises by the order ----
Ar = read_mpd_sheet(xl, 'Press Release Window', 'date'); v3 = Ar.v('OIS_3M'); v3 = v3(:); [t3, l3] = ismember(ed, Ar.dn(:)); e3 = nan(numel(ed), 1); e3(t3) = v3(l3(t3));
ea = zeros(numel(ed), 1); [tf, loc] = ismember(ed, rd); ea(tf) = rb(loc(tf)); emv = ea ~= 0;
C5 = {'shared day (the MPC 45 minutes before)', ~only; sprintf('the MPC 1-%d days before', nr), only & sinceM <= nr; 'the ECB spoke first', only & sinceM > nr};
fprintf('\n5. Mean absolute ECB surprise (bp), %s, by the order of the decisions\n', Sm{1, 1});
fprintf('   %-40s | %-34s | %-34s\n   %-40s | %4s %14s %14s | %4s %14s %14s\n', '', 'ECB changed rates', 'ECB held', 'ECB decision', 'n', 'OIS 3M', 'Bund 2Y', 'n', 'OIS 3M', 'Bund 2Y');
S.ecb_size = struct('group', {}, 'n_change', {}, 'ois_change', {}, 'bund_change', {}, 'n_hold', {}, 'ois_hold', {}, 'bund_hold', {}); fin = isfinite(e3) & isfinite(e2);
for c = 1:3
    a = C5{c, 2} & emv & fin; h = C5{c, 2} & ~emv & fin;
    S.ecb_size(end + 1) = struct('group', C5{c, 1}, 'n_change', sum(a), 'ois_change', mean(abs(e3(a))), 'bund_change', mean(abs(e2(a))), 'n_hold', sum(h), 'ois_hold', mean(abs(e3(h))), 'bund_hold', mean(abs(e2(h))));
    r = S.ecb_size(end); fprintf('   %-40s | %4d %14.2f %14.2f | %4d %14.2f %14.2f\n', r.group, r.n_change, r.ois_change, r.bund_change, r.n_hold, r.ois_hold, r.bund_hold);
end
ok = emv & fin; X = [ones(sum(ok), 1), double(~only(ok))]; [b5, s5] = ols_hc(abs(e3(ok)), X); [b6, s6] = ols_hc(abs(e2(ok)), X);
fprintf('   ECB rate changes (%d): shared day against the others, OIS 3M %+.2f bp (%.2f), Bund 2Y %+.2f bp (%.2f)\n', sum(ok), b5(2), s5(2), b6(2), s6(2));

% ---- 6. stock prices in the window, by the order ----
f1 = 100 * E.col('FSScm1'); f1 = f1(:); fs = E.col('.FTAS'); fs = fs(:);
vr = Ar.v('DE2Y'); vr = vr(:); er = nan(numel(ed), 1); er(t3) = vr(l3(t3)); vs = Ar.v('STOXX50'); vs = vs(:); sx = nan(numel(ed), 1); sx(t3) = vs(l3(t3));
G6 = {'BoE window, same day (the MPC first)', g & since == 0, f1, fs; sprintf('BoE window, ECB 1-%d days before', nr), g & since >= 1 & since <= nr, f1, fs; ...
      'BoE window, no recent ECB decision', g & since > nr, f1, fs; 'ECB release, shared day (the MPC 45 minutes before)', ~only, er, sx; 'ECB release, the ECB spoke first', only & sinceM > nr, er, sx};
fprintf('\n6. Stock prices in the window, %s: share of events with rates and stocks moving the same way, and the response of stocks to a surprise of 10 bp\n', Sm{1, 1});
fprintf('   (BoE: first short-sterling future and FTSE All-Share; ECB: 2-year Bund and Stoxx 50 in the release window)\n');
S.stocks = struct('group', {}, 'n', {}, 'same_sign', {}, 'b', {}, 'se', {});
for q = 1:size(G6, 1)
    x = G6{q, 3}; z = G6{q, 4}; ok = G6{q, 2} & isfinite(x) & isfinite(z) & x ~= 0 & z ~= 0; [b, se] = ols_hc(z(ok), [ones(sum(ok), 1), x(ok) / 10]);
    S.stocks(end + 1) = struct('group', G6{q, 1}, 'n', sum(ok), 'same_sign', mean(sign(x(ok)) == sign(z(ok))), 'b', b(2), 'se', se(2));
    fprintf('   %-52s same way %3.0f%% of %3d | stocks %+.2f%% (%.2f)\n', G6{q, 1}, 100 * S.stocks(end).same_sign, sum(ok), b(2), se(2));
end

if opt.save_table
    f = fullfile(P.output, 'uk_ecb_order.csv'); fid = fopen(f, 'w'); fprintf(fid, 'table,sample_or_group,row,n,value_1,value_2\n');
    for r = S.order, fprintf(fid, 'mean abs (target; future 4) when Bank Rate changed,%s,"%s",%d,%.4f,%.4f\nmean abs (target; future 4) when Bank Rate held,%s,"%s",%d,%.4f,%.4f\n', ...
        r.sample, r.group, r.n_change, r.target_change, r.future4_change, r.sample, r.group, r.n_hold, r.target_hold, r.future4_hold); end
    for r = S.uk_on_ecb, fprintf(fid, 'UK 1-year gilt on the ECB surprise (b; se),"%s",,%d,%.4f,%.4f\n', r.group, r.n, r.b, r.se); end
    for r = S.ir, fprintf(fid, 'mean abs target (all; when Bank Rate changed),"%s",,%d,%.4f,%.4f\n', r.group, r.n, r.target, r.target_change); end
    for r = S.ecb_size, fprintf(fid, 'mean abs ECB surprise when the ECB changed rates (OIS 3M; Bund 2Y),"%s",,%d,%.4f,%.4f\n', r.group, r.n_change, r.ois_change, r.bund_change); end
    for r = S.stocks, fprintf(fid, 'stocks in the window (share same way; response per 10 bp),"%s",,%d,%.4f,%.4f\n', r.group, r.n, r.same_sign, r.b); end
    fclose(fid); fprintf('wrote %s\n', f);
end
if opt.make_figure
    W = 13.6; Hh = 4.8; f = figure('visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0 0 W Hh], 'PaperUnits', 'inches', 'PaperPosition', [0 0 W Hh], 'PaperSize', [W Hh]);
    draw(f, S, Sm); out = fullfile(P.figures, 'uk_ecb_order.png'); print(f, out, '-dpng', '-r130'); close(f); fprintf('saved %s\n', out);
end
if opt.show_figure
    f = figure('Color', 'w', 'Name', 'Order of the two decisions', 'NumberTitle', 'off', 'Units', 'normalized', 'OuterPosition', [0.04 0.25 0.92 0.55]); draw(f, S, Sm); drawnow;
end
end

function draw(f, S, Sm)
navy = hex2rgb('#17365d'); orange = hex2rgb('#d95319'); ink = hex2rgb('#333333'); grey = hex2rgb('#b9c2ce');
r = S.order(strcmp({S.order.sample}, Sm{2, 1})); lab = cellfun(@(s, n) sprintf('%s (%d)', strrep(s, ' (MPC first)', ''), n), {r.group}, {r.n_change}, 'UniformOutput', false);
ax = axes('Parent', f, 'Position', [0.06 0.14 0.40 0.66]); hold(ax, 'on');
b = bar(ax, 1:3, [[r.target_change]', [r.future4_change]'], 'BarWidth', 0.8); set(b(1), 'FaceColor', navy, 'EdgeColor', 'none'); set(b(2), 'FaceColor', orange, 'EdgeColor', 'none');
set(ax, 'XLim', [0.4 3.6], 'XTick', 1:3, 'XTickLabel', lab, 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
ylabel(ax, 'mean absolute surprise (bp)', 'FontSize', 9, 'Color', ink); legend(ax, {'target factor', 'fourth short-sterling future'}, 'Location', 'northeast', 'Box', 'off', 'FontSize', 8.5);
title(ax, sprintf('a. Meetings at which Bank Rate changed, %s, by the last ECB decision (number of meetings)', Sm{2, 1}), 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
u = S.uk_on_ecb([1 4]); ax2 = axes('Parent', f, 'Position', [0.58 0.14 0.38 0.66]); hold(ax2, 'on');
for q = 1:2, plot(ax2, [q q], u(q).b + 1.96 * u(q).se * [-1 1], '-', 'Color', navy, 'LineWidth', 1.6); plot(ax2, q, u(q).b, 'o', 'Color', navy, 'MarkerFaceColor', navy, 'MarkerSize', 6); end
plot(ax2, [0.4 2.6], [0 0], '-', 'Color', grey);
set(ax2, 'XLim', [0.4 2.6], 'XTick', 1:2, 'XTickLabel', {sprintf('ECB days without an MPC announcement (%d)', u(1).n), sprintf('shared days (%d)', u(2).n)}, 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
ylabel(ax2, 'bp per bp of the 2-year Bund surprise', 'FontSize', 9, 'Color', ink);
title(ax2, sprintf('b. One-day change of the UK 1-year gilt on the ECB surprise, %s (95%% interval)', Sm{1, 1}), 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
annotation(f, 'textbox', [0.01 0.89 0.98 0.09], 'String', 'Who speaks first: the BoE surprises by the order of the MPC and ECB decisions', 'EdgeColor', 'none', 'FontSize', 12, 'FontWeight', 'bold', 'Color', navy, 'Interpreter', 'none');
try, set([ax ax2], 'GridColor', grey); catch, end
end
