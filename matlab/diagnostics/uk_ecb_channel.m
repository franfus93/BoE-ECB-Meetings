function S = uk_ecb_channel(opt)
% UK_ECB_CHANNEL  Is there a channel from the ECB to the Bank of England surprises
% on the days both decided? Five checks on the MPC announcements.
%
%   S = uk_ecb_channel(opt), with the fields of OPT (defaults in brackets)
%   first_year, last_year   sample of the MPC announcements [1997, 2019]
%   period       [first last]: the years of the within-period comparisons, when
%                123 of the 126 shared days fell [1999 2014]
%   subperiod    [first last]: check 5 is repeated on these years [2001 2007]
%   make_figure [true], show_figure [true], save_table [true]
%
% 1. Calendar. Which months have a shared day, by the weekday of the first day
%    of the month; in the other months, how many days the MPC decided after the
%    ECB. The more the calendar decides, the less the split has to do with the
%    economy.
% 2. Surprises. Correlation of the BoE window surprises (target, path and QE
%    factors, sterling against the euro, FTSE All-Share) with the ECB surprises
%    of the same day (EA-MPD), with and without 6 November 2008; and, in the
%    months without a shared day, with the ECB surprise of the same month.
% 3. Reading of the BoE decision in its own window: the response of the FTSE
%    All-Share, sterling against the euro and the dollar and the 10-year gilt
%    to the target factor, on shared days (with and without 6 November 2008)
%    and on other days.
% 4. Same-day spillover. One-day change of the 1-year gilt yield (Bank of
%    England curve) and of the sterling index on the target factor, on shared
%    days and on other days, and on shared days with the ECB surprises added.
%
% 5. Incomplete reaction. The change of the 1-year gilt yield, the sterling
%    index and (with data/licensed/lseg_daily.csv) the FTSE All-Share from the
%    close before the announcement to the close of the day and of the next
%    three days, on the target factor, on shared days and on other days. If
%    markets hold back until the ECB has spoken, the response on shared days is
%    smaller at the close of the day and catches up afterwards. The day before
%    the announcement is a placebo.
%
%   S   .calendar, .gap, .corr (and .corr_ex without 6 Nov 2008), .reading, .daily,
%       .days (check 5: b and se by series, group and day)
% Output: results/figures/uk_ecb_channel.png, uk_ecb_channel_days.png (check 5) and
% results/output/uk_ecb_channel.csv.
% The proxy VAR with the ECB surprises taken out of the instrument: ecb_channel.m.
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('first_year', 1997, 'last_year', 2019, 'period', [1999 2014], 'subperiod', [2001 2007], 'make_figure', true, 'show_figure', true, 'save_table', true));
E = uk_mpd(P); dd = E.dd(:); mpc = E.isMPC(:);
xl = fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx');
Ar = read_mpd_sheet(xl, 'Press Release Window', 'date'); Ac = read_mpd_sheet(xl, 'Press Conference Window', 'date'); Ae = read_mpd_sheet(xl, 'Monetary Event Window', 'date');
edn = Ae.dn(:); ecb = ismember(dd, edn);
g = mpc & dd >= datenum(opt.first_year, 1, 1) & dd <= datenum(opt.last_year, 12, 31);
dv = datevec(dd); inper = dv(:, 1) >= opt.period(1) & dv(:, 1) <= opt.period(2); ptxt = sprintf('%d-%d', opt.period(1), opt.period(2));
nov08 = datenum(2008, 11, 6);

% ---- 1. calendar ----
k = find(g & inper); wd1 = weekday(datenum(dv(k, 1), dv(k, 2), 1)); wn = {'Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'};
ord = [2 3 4 5 6 7 1]; C = zeros(7, 2);
for i = 1:7, C(i, :) = [sum(wd1 == ord(i)), sum(wd1 == ord(i) & ecb(k))]; end
fprintf('\n1. Calendar: MPC announcements of %s by the weekday of the first day of the month\n   %-10s %7s %8s %7s\n', ptxt, 'month starts on', 'months', 'shared', 'share');
for i = 1:7, fprintf('   %-15s %7d %8d %6.0f%%\n', wn{ord(i)}, C(i, 1), C(i, 2), 100 * C(i, 2) / max(C(i, 1), 1)); end
sh4 = ismember(wd1, [6 7 1 2]);                          % month starts Friday to Monday: first Thursday = Thursday after the first Monday
fprintf('   months starting Friday to Monday: %d of %d shared; months starting Tuesday to Thursday: %d of %d shared\n', sum(ecb(k) & sh4), sum(sh4), sum(ecb(k) & ~sh4), sum(~sh4));
kn = k(~ecb(k)); gap = nan(numel(kn), 1);                % other days: distance to the ECB decision of the same month
edv = datevec(edn);
for i = 1:numel(kn)
    j = find(edv(:, 1) == dv(kn(i), 1) & edv(:, 2) == dv(kn(i), 2)); if isempty(j), continue; end
    [~, q] = min(abs(edn(j) - dd(kn(i)))); gap(i) = dd(kn(i)) - edn(j(q));
end
gk = gap(isfinite(gap));
fprintf('   other days (%d, %d with an ECB decision in the same month): the MPC decided after the ECB in %d, before in %d; median gap %+.0f days\n', ...
        numel(kn), numel(gk), sum(gk > 0), sum(gk < 0), median(gk));
S.calendar = [{'weekday', 'months', 'shared'}; [wn(ord)', num2cell(C)]]; S.gap = gk;

% ---- 2. surprises ----
B = {'target factor', 100 * E.T(:); 'path factor', 100 * E.P(:); 'QE factor', 100 * E.Q(:); 'euro per pound', -E.col('EURGBP='); 'FTSE All-Share', E.col('.FTAS')};
X = {'OIS 3M, decision', Ar, 'OIS_3M'; '2Y Bund, decision', Ar, 'DE2Y'; '2Y Bund, conference', Ac, 'DE2Y'; '10Y Bund, both', Ae, 'DE10Y'; 'euro per pound, both', Ae, 'EURGBP'; 'Stoxx 50, both', Ae, 'STOXX50'};
ks = find(g & ecb); nB = size(B, 1); nX = size(X, 1); Xs = nan(numel(ks), nX);
for j = 1:nX
    v = X{j, 2}.v(X{j, 3}); v = v(:); [tf, loc] = ismember(dd(ks), X{j, 2}.dn(:)); Xs(tf, j) = v(loc(tf));
    if strcmp(X{j, 3}, 'EURGBP'), Xs(:, j) = -Xs(:, j); end   % EA-MPD quotes pounds per euro: minus = sterling up
end
Bs = zeros(numel(ks), nB); for i = 1:nB, v = B{i, 2}; Bs(:, i) = v(ks); end
R = nan(nB, nX); Rx = R; N = R; ex = dd(ks) ~= nov08;
for i = 1:nB
    for j = 1:nX
        ok = isfinite(Bs(:, i)) & isfinite(Xs(:, j)); N(i, j) = sum(ok);
        if sum(ok) > 5, R(i, j) = corr1(Bs(ok, i), Xs(ok, j)); Rx(i, j) = corr1(Bs(ok & ex, i), Xs(ok & ex, j)); end
    end
end
fprintf('\n2. Surprises on the %d shared days of %d-%d: correlation of the BoE window (rows) with the ECB windows (columns)\n', numel(ks), opt.first_year, opt.last_year);
fprintf('   sterling and euro-sterling are signed so that a rise is a stronger pound; two standard errors of a zero correlation: %.2f\n', 2 / sqrt(max(N(:))));
print_corr(B(:, 1), X(:, 1), R, 'all shared days'); print_corr(B(:, 1), X(:, 1), Rx, 'without 6 November 2008');
S.corr = R; S.corr_ex = Rx; S.corr_rows = B(:, 1)'; S.corr_cols = X(:, 1)'; S.corr_n = N;
% months without a shared day: the ECB surprise of the same month
kq = kn(isfinite(gap)); eq = nan(numel(kq), 1); v = Ar.v('OIS_3M'); v = v(:);
for i = 1:numel(kq), [tf, loc] = ismember(dd(kq(i)) - gap(find(kn == kq(i), 1)), Ar.dn(:)); if tf, eq(i) = v(loc); end, end
tq = 100 * E.T(kq); ok = isfinite(tq) & isfinite(eq); gq = gap(isfinite(gap));
af = ok & gq > 0; ia = find(af); loo = arrayfun(@(i) corr1(tq(setdiff(ia, i)), eq(setdiff(ia, i))), ia); [~, w] = max(abs(loo - corr1(tq(af), eq(af))));
S.other_month = struct('n', sum(ok), 'corr', corr1(tq(ok), eq(ok)), 'n_after', sum(af), 'corr_after', corr1(tq(af), eq(af)), 'rank_after', corr1(rank_(tq(af)), rank_(eq(af))), ...
    'corr_after_without', loo(w), 'without', dd(kq(ia(w))));
fprintf(['   other days of %s: correlation of the target factor with the ECB decision surprise (OIS 3M) of the same month %+.2f (%d months);\n' ...
         '   when the MPC decided after the ECB %+.2f (%d months; rank correlation %+.2f; %+.2f without %s)\n'], ...
        ptxt, S.other_month.corr, S.other_month.n, S.other_month.corr_after, S.other_month.n_after, S.other_month.rank_after, loo(w), datestr(dd(kq(ia(w))), 'dd mmm yyyy'));

% ---- 3. reading of the BoE decision in its own window ----
T10 = 10 * E.T(:);                                        % in units of 10 bp
Yw = {'FTSE All-Share (%)', E.col('.FTAS'); 'euro per pound (%)', -E.col('EURGBP='); 'dollar per pound (%)', E.col('GBP='); '10-year gilt (bp)', 100 * E.col('GB10YT=RR')};
Gp = {'shared days', g & ecb & inper; 'other days', g & ~ecb & inper; 'shared, no 6 Nov 2008', g & ecb & inper & dd ~= nov08};
fprintf('\n3. The BoE window, announcements of %s: response to a target surprise of 10 bp (robust standard errors)\n   %-22s', ptxt, '');
for q = 1:3, fprintf(' %24s', Gp{q, 1}); end, fprintf('\n');
S.reading = struct();
for i = 1:size(Yw, 1)
    fprintf('   %-22s', Yw{i, 1});
    for q = 1:3
        y = Yw{i, 2}; y = y(:); ok = Gp{q, 2} & isfinite(y) & isfinite(T10); [b, se] = ols_hc(y(ok), [ones(sum(ok), 1), T10(ok)]);
        fprintf(' %+10.2f (%.2f) n=%-4d', b(2), se(2), sum(ok)); S.reading(i, q).name = Yw{i, 1}; S.reading(i, q).group = Gp{q, 1}; S.reading(i, q).b = b(2); S.reading(i, q).se = se(2); S.reading(i, q).n = sum(ok);
    end
    fprintf('\n');
end
fs = E.col('.FTAS'); f1 = E.col('FSScm1'); fprintf('   %-22s', 'rate and stocks move the same way');
for q = 1:3
    ok = Gp{q, 2} & isfinite(fs) & isfinite(f1) & fs ~= 0 & f1 ~= 0; S.same_sign(q) = mean(sign(fs(ok)) == sign(f1(ok)));
    fprintf(' %15.0f%% of %-6d', 100 * S.same_sign(q), sum(ok));
end
fprintf('\n   %-22s', 'target factor, s.d. (bp)'); for q = 1:3, ok = Gp{q, 2} & isfinite(E.T(:)); fprintf(' %19.1f      ', 100 * std(E.T(ok))); end, fprintf('\n');

% ---- 4. same-day spillover ----
Ty = read_table_csv(fullfile(P.data, 'derived', 'uk_yc_short_daily.csv')); [ky, vy] = tseries(Ty, 'gs1.0');
Te = read_table_csv(fullfile(P.data, 'derived', 'uk_eri_daily.csv')); [ke, ve] = tseries(Te, 'eri');
D = {'1-year gilt yield (bp)', daily_change(ky, vy, dd, 5, 100); 'sterling index (%)', daily_change(ke, log(ve), dd, 5, 100)};
e3 = nan(numel(dd), 1); v = Ar.v('OIS_3M'); v = v(:); [tf, loc] = ismember(dd, Ar.dn(:)); e3(tf) = v(loc(tf));
e2 = nan(numel(dd), 1); v = Ae.v('DE2Y'); v = v(:); [tf, loc] = ismember(dd, Ae.dn(:)); e2(tf) = v(loc(tf));
tb = 100 * E.T(:);
fprintf('\n4. One-day changes on the announcements of %s, on the target factor (per bp; robust standard errors)\n', ptxt);
fprintf('   %-24s %-34s %9s %7s %6s %5s\n', '', 'days', 'BoE', '(s.e.)', 'R2', 'n');
S.daily = struct('name', {}, 'spec', {}, 'b', {}, 'se', {}, 'r2', {}, 'n', {}); keepfig = [];
for i = 1:size(D, 1)
    y = D{i, 2};
    specs = {'other days', g & ~ecb & inper, []; 'shared days', g & ecb & inper, []; 'shared days, with the ECB surprises', g & ecb & inper, [e3, e2]; ...
             'shared days, without 6 Nov 2008', g & ecb & inper & dd ~= nov08, []};
    for q = 1:size(specs, 1)
        Z = specs{q, 3}; ok = specs{q, 2} & isfinite(y) & isfinite(tb); if ~isempty(Z), ok = ok & all(isfinite(Z), 2); end
        Xr = [ones(sum(ok), 1), tb(ok)]; if ~isempty(Z), Xr = [Xr, Z(ok, :)]; end %#ok<AGROW>
        [b, se, res] = ols_hc(y(ok), Xr); r2 = 1 - sum(res .^ 2) / sum((y(ok) - mean(y(ok))) .^ 2);
        S.daily(end + 1) = struct('name', D{i, 1}, 'spec', specs{q, 1}, 'b', b', 'se', se', 'r2', r2, 'n', sum(ok));
        fprintf('   %-24s %-34s %+9.2f (%5.2f) %6.2f %5d', D{i, 1}, specs{q, 1}, b(2), se(2), r2, sum(ok));
        if ~isempty(Z), fprintf('   ECB OIS 3M %+.2f (%.2f), 2Y Bund %+.2f (%.2f)', b(3), se(3), b(4), se(4)); end
        fprintf('\n');
    end
    if i == 1, keepfig = {tb, y, g & ecb & inper, g & ~ecb & inper}; end
end

% ---- 5. incomplete reaction: from the close before to the close of the day and of the next days ----
H = 3; Sr = {'1-year gilt yield (bp)', ky, vy, 100; 'sterling index (%)', ke, log(ve), 100};
fl = fullfile(P.licensed, 'lseg_daily.csv');
if exist(fl, 'file'), [kf, vf] = tseries(read_table_csv(fl), '.FTAS|TRDPRC_1'); Sr(end + 1, :) = {'FTSE All-Share (%)', kf, log(vf), 100}; end
sp = opt.subperiod; insub = dv(:, 1) >= sp(1) & dv(:, 1) <= sp(2); stxt = sprintf('%d-%d', sp(1), sp(2));
Gd = {['shared days, ' ptxt], g & ecb & inper & dd ~= nov08; ['other days, ' ptxt], g & ~ecb & inper; ['shared days, ' stxt], g & ecb & insub; ['other days, ' stxt], g & ~ecb & insub};
fprintf(['\n5. Incomplete reaction: response to a target surprise of 10 bp, from the close before the announcement (robust standard errors;\n' ...
         '   shared days without 6 November 2008)\n   %-24s %-24s %4s %14s %14s %14s %14s %14s %14s\n'], '', 'days', 'n', 'day before', 'close of day', 'next day only', 'to day +1', 'to day +2', 'to day +3');
S.days = struct('name', {}, 'group', {}, 'n', {}, 'b', {}, 'se', {}, 'next_b', {}, 'next_se', {});
for i = 1:size(Sr, 1)
    M = close_path(Sr{i, 2}, Sr{i, 3}, dd, Sr{i, 4}, H);      % columns: day before, then cumulative to day 0, 1, ..., H
    for q = 1:size(Gd, 1)
        ok = Gd{q, 2} & isfinite(T10) & all(isfinite(M), 2); b = nan(1, H + 2); se = b;
        for c = 1:H + 2, [bb, ss] = ols_hc(M(ok, c), [ones(sum(ok), 1), T10(ok)]); b(c) = bb(2); se(c) = ss(2); end
        [bn, sn] = ols_hc(M(ok, 3) - M(ok, 2), [ones(sum(ok), 1), T10(ok)]);
        S.days(end + 1) = struct('name', Sr{i, 1}, 'group', Gd{q, 1}, 'n', sum(ok), 'b', b, 'se', se, 'next_b', bn(2), 'next_se', sn(2));
        fprintf('   %-24s %-24s %4d %+7.2f (%4.2f) %+7.2f (%4.2f) %+7.2f (%4.2f)', Sr{i, 1}, Gd{q, 1}, sum(ok), b(1), se(1), b(2), se(2), bn(2), sn(2));
        for c = 3:H + 2, fprintf(' %+7.2f (%4.2f)', b(c), se(c)); end, fprintf('\n');
    end
    for q = [1 3]                                              % shared minus other, next day only
        ok = (Gd{q, 2} | Gd{q + 1, 2}) & isfinite(T10) & all(isfinite(M), 2); sh = double(Gd{q, 2}(ok));
        [bd, sd] = ols_hc(M(ok, 3) - M(ok, 2), [ones(sum(ok), 1), sh, T10(ok), sh .* T10(ok)]);
        fprintf('   %-24s next day only, shared minus other, %s: %+.2f (%.2f), t = %.1f\n', '', strrep(Gd{q, 1}, 'shared days, ', ''), bd(4), sd(4), bd(4) / sd(4));
    end
end

% ---- output ----
if opt.save_table
    f = fullfile(P.output, 'uk_ecb_channel.csv'); fid = fopen(f, 'w');
    fprintf(fid, 'table,row,column,value,n\n');
    for i = 1:7, fprintf(fid, 'calendar,%s,months,%d,\ncalendar,%s,shared,%d,\n', wn{ord(i)}, C(i, 1), wn{ord(i)}, C(i, 2)); end
    for i = 1:nB, for j = 1:nX, fprintf(fid, 'correlation,%s,"%s",%.4f,%d\ncorrelation without 6 Nov 2008,%s,"%s",%.4f,%d\n', B{i, 1}, X{j, 1}, R(i, j), N(i, j), B{i, 1}, X{j, 1}, Rx(i, j), N(i, j) - 1); end, end
    for i = 1:numel(S.reading), fprintf(fid, 'window response per 10 bp,%s,%s,%.4f,%d\n', S.reading(i).name, S.reading(i).group, S.reading(i).b, S.reading(i).n); end
    for i = 1:numel(S.daily), fprintf(fid, 'one-day change per bp,%s,"%s",%.4f,%d\n', S.daily(i).name, S.daily(i).spec, S.daily(i).b(2), S.daily(i).n); end
    dn_ = [{'day before'}, arrayfun(@(h) sprintf('to close of day +%d', h), 0:H, 'UniformOutput', false)];
    for i = 1:numel(S.days), for c = 1:H + 2, fprintf(fid, 'from the close before per 10 bp: %s,"%s",%s,%.4f,%d\n', S.days(i).name, S.days(i).group, dn_{c}, S.days(i).b(c), S.days(i).n); end, end
    fclose(fid); fprintf('wrote %s\n', f);
end
if opt.make_figure
    W = 13.6; Hh = 8.2; f = figure('visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0 0 W Hh], 'PaperUnits', 'inches', 'PaperPosition', [0 0 W Hh], 'PaperSize', [W Hh]);
    draw(f, C, wn(ord), S, keepfig, ptxt, opt); out = fullfile(P.figures, 'uk_ecb_channel.png'); print(f, out, '-dpng', '-r130'); close(f); fprintf('saved %s\n', out);
end
if opt.make_figure
    W = 13.6; Hh = 4.6; f = figure('visible', 'off', 'Color', 'w', 'Units', 'inches', 'Position', [0 0 W Hh], 'PaperUnits', 'inches', 'PaperPosition', [0 0 W Hh], 'PaperSize', [W Hh]);
    draw_days(f, S.days, H, ptxt); out = fullfile(P.figures, 'uk_ecb_channel_days.png'); print(f, out, '-dpng', '-r130'); close(f); fprintf('saved %s\n', out);
end
if opt.show_figure
    f = figure('Color', 'w', 'Name', 'Incomplete reaction?', 'NumberTitle', 'off', 'Units', 'normalized', 'OuterPosition', [0.04 0.25 0.92 0.5]); draw_days(f, S.days, H, ptxt); drawnow;
end
if opt.show_figure
    f = figure('Color', 'w', 'Name', 'Is there an ECB channel?', 'NumberTitle', 'off', 'Units', 'normalized', 'OuterPosition', [0.04 0.05 0.92 0.9]); draw(f, C, wn(ord), S, keepfig, ptxt, opt); drawnow;
end
end

function M = close_path(k, v, dates, scale, H)
% change of a daily series around each date: column 1 the day before (close -2 to
% close -1), then from close -1 to the close of day 0, 1, ..., H; NaN if a day is
% missing or the neighbouring observations are more than five days apart
[k, o] = sort(k); v = v(o); M = nan(numel(dates), H + 2); [tf, j] = ismember(dates, k);
for i = find(tf(:) & j(:) > 2 & j(:) + H <= numel(k))'
    if k(j(i)) - k(j(i) - 2) > 7 || k(j(i) + H) - k(j(i)) > H + 6, continue; end
    M(i, 1) = scale * (v(j(i) - 1) - v(j(i) - 2)); M(i, 2:end) = scale * (v(j(i):j(i) + H) - v(j(i) - 1))';
end
end

function draw_days(f, D, H, ptxt)
navy = hex2rgb('#17365d'); orange = hex2rgb('#d95319'); ink = hex2rgb('#333333'); grey = hex2rgb('#b9c2ce');
names = unique({D.name}, 'stable'); n = numel(names); x = 0:H; cols = {orange, navy}; lab = {'shared days', 'other days'};
for i = 1:n
    ax = axes('Parent', f, 'Position', [0.06 + (i - 1) * 0.94 / n, 0.16, 0.94 / n - 0.07, 0.62]); hold(ax, 'on'); k = find(strcmp({D.name}, names{i})); hh = zeros(1, 2);
    for q = 1:2
        d = D(k(q)); xx = x + (q - 1.5) * 0.12; b = d.b(2:end); se = d.se(2:end);
        for c = 1:numel(x), plot(ax, [xx(c) xx(c)], b(c) + 1.96 * se(c) * [-1 1], '-', 'Color', cols{q}, 'LineWidth', 1.4); end
        hh(q) = plot(ax, xx, b, '-o', 'Color', cols{q}, 'MarkerFaceColor', cols{q}, 'MarkerSize', 5, 'LineWidth', 1.4);
    end
    plot(ax, [-0.4 H + 0.4], [0 0], '-', 'Color', grey);
    set(ax, 'XLim', [-0.4 H + 0.4], 'XTick', x, 'XTickLabel', [{'day of the decision'}, arrayfun(@(h) sprintf('+%d', h), 1:H, 'UniformOutput', false)], 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
    xlabel(ax, 'close of', 'FontSize', 9, 'Color', ink); title(ax, names{i}, 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
    if i == 1, legend(ax, hh, lab, 'Location', 'southeast', 'Box', 'off', 'FontSize', 8.5); ylabel(ax, 'response to a target surprise of 10 bp', 'FontSize', 9, 'Color', ink); end
    try, set(ax, 'GridColor', grey); catch, end
end
annotation(f, 'textbox', [0.01 0.88 0.98 0.10], 'String', sprintf('From the close before the MPC announcement to the close of each day: shared days and other days, %s', ptxt), ...
           'EdgeColor', 'none', 'FontSize', 12, 'FontWeight', 'bold', 'Color', navy, 'Interpreter', 'none');
annotation(f, 'textbox', [0.01 0.0 0.98 0.06], 'String', 'Regression on the target factor of the UK-MPD, 95% intervals with robust standard errors; shared days without 6 November 2008.', ...
           'EdgeColor', 'none', 'FontSize', 8, 'Color', hex2rgb('#8a94a3'), 'Interpreter', 'none');
end

function r = rank_(x)
[~, o] = sort(x); r = zeros(size(x)); r(o) = 1:numel(x);
end

function print_corr(rows, cols, R, label)
fprintf('   %s\n   %-16s', label, ''); for j = 1:numel(cols), fprintf(' %21s', cols{j}); end, fprintf('\n');
for i = 1:numel(rows), fprintf('   %-16s', rows{i}); for j = 1:numel(cols), fprintf(' %+21.2f', R(i, j)); end, fprintf('\n'); end
end

function draw(f, C, wn, S, K, ptxt, opt)
navy = hex2rgb('#17365d'); orange = hex2rgb('#d95319'); ink = hex2rgb('#333333'); grey = hex2rgb('#b9c2ce');
% a. calendar
ax = axes('Parent', f, 'Position', [0.06 0.57 0.40 0.30]); hold(ax, 'on');
b = bar(ax, 1:7, [C(:, 2), C(:, 1) - C(:, 2)], 'stacked', 'BarWidth', 0.7); set(b(1), 'FaceColor', orange, 'EdgeColor', 'none'); set(b(2), 'FaceColor', navy, 'EdgeColor', 'none');
set(ax, 'XLim', [0.4 7.6], 'XTick', 1:7, 'XTickLabel', cellfun(@(s) s(1:3), wn, 'UniformOutput', false), 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
xlabel(ax, 'weekday of the first day of the month', 'FontSize', 9, 'Color', ink); ylabel(ax, 'MPC announcements', 'FontSize', 9, 'Color', ink);
title(ax, sprintf('a. Shared days (orange) by how the month starts, %s', ptxt), 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
% b. correlations of the target factor with the ECB surprises
ax2 = axes('Parent', f, 'Position', [0.56 0.57 0.42 0.30]); hold(ax2, 'on'); nX = size(S.corr, 2);
b2 = bar(ax2, 1:nX, [S.corr(1, :)', S.corr_ex(1, :)'], 'BarWidth', 0.8); set(b2(1), 'FaceColor', grey, 'EdgeColor', 'none'); set(b2(2), 'FaceColor', navy, 'EdgeColor', 'none');
se2 = 2 / sqrt(max(S.corr_n(:))); plot(ax2, [0.4 nX + 0.6], [se2 se2], '--', 'Color', orange); plot(ax2, [0.4 nX + 0.6], -[se2 se2], '--', 'Color', orange);
set(ax2, 'XLim', [0.4 nX + 0.6], 'YLim', [-0.6 0.6], 'XTick', 1:nX, 'XTickLabel', strrep(S.corr_cols, ', ', ' '), 'FontSize', 7.5, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
ylabel(ax2, 'correlation', 'FontSize', 9, 'Color', ink);
title(ax2, 'b. Target factor and the ECB surprises of the same day (navy: without 6 Nov 2008)', 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
% c. one-day change of the 1-year gilt yield on the target factor
ax3 = axes('Parent', f, 'Position', [0.06 0.09 0.40 0.34]); hold(ax3, 'on'); tb = K{1}; y = K{2}; cols = {orange, navy}; hh = zeros(1, 2);
for q = [2 1]
    ok = K{2 + q} & isfinite(tb) & isfinite(y); hh(q) = plot(ax3, tb(ok), y(ok), 'o', 'Color', cols{q}, 'MarkerFaceColor', cols{q}, 'MarkerSize', 3.5);
    bb = [ones(sum(ok), 1), tb(ok)] \ y(ok); xx = [min(tb(ok)) max(tb(ok))]; plot(ax3, xx, bb(1) + bb(2) * xx, '-', 'Color', cols{q}, 'LineWidth', 1.4);
end
set(ax3, 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on', 'XGrid', 'on');
xlabel(ax3, 'target factor in the BoE window (bp)', 'FontSize', 9, 'Color', ink); ylabel(ax3, 'one-day change of the 1-year gilt yield (bp)', 'FontSize', 9, 'Color', ink);
legend(ax3, hh, {'shared days', 'other days'}, 'Location', 'northwest', 'Box', 'off', 'FontSize', 8.5);
title(ax3, sprintf('c. The window surprise in the close-to-close change, %s', ptxt), 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
% d. reading in the window
ax4 = axes('Parent', f, 'Position', [0.56 0.09 0.42 0.34]); hold(ax4, 'on'); nr = size(S.reading, 1);
c3 = {orange, navy, orange}; mk = {'o', 'o', 's'}; fc = {orange, navy, 'w'};
for i = 1:nr
    for q = 1:3
        x = i + (q - 2) * 0.25; r = S.reading(i, q); plot(ax4, [x x], r.b + 1.96 * r.se * [-1 1], '-', 'Color', c3{q}, 'LineWidth', 1.6);
        plot(ax4, x, r.b, mk{q}, 'Color', c3{q}, 'MarkerFaceColor', fc{q}, 'MarkerSize', 5);
    end
end
plot(ax4, [0.4 nr + 0.6], [0 0], '-', 'Color', grey);
set(ax4, 'XLim', [0.4 nr + 0.6], 'XTick', 1:nr, 'XTickLabel', arrayfun(@(r) r.name, S.reading(:, 1), 'UniformOutput', false), 'FontSize', 8.5, 'XColor', ink, 'YColor', ink, 'Box', 'off', 'TickDir', 'out', 'YGrid', 'on');
ylabel(ax4, 'response to a target surprise of 10 bp', 'FontSize', 9, 'Color', ink);
title(ax4, 'd. The BoE window: shared days (orange; hollow: no 6 Nov 2008), other days (navy)', 'FontSize', 10, 'FontWeight', 'normal', 'Color', ink);
annotation(f, 'textbox', [0.01 0.93 0.98 0.06], 'String', sprintf('Is there a channel from the ECB to the Bank of England surprises on shared days? MPC announcements, %d-%d', opt.first_year, opt.last_year), ...
           'EdgeColor', 'none', 'FontSize', 12, 'FontWeight', 'bold', 'Color', navy, 'Interpreter', 'none');
try, set([ax ax2 ax3 ax4], 'GridColor', grey); catch, end
end
