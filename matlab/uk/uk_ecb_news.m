function [X, info] = uk_ecb_news(opt)
% UK_ECB_NEWS  UK monetary policy news on the ECB decision days without an MPC
% announcement, in the units of the target factor of the UK-MPD, to be added to
% the Bank of England surprises (option extra_events of UK_BRAUN_VAR).
%
%   [X, info] = uk_ecb_news(opt), with the fields of OPT (defaults in brackets)
%   measure      'fitted': the ECB surprise of the day times its pass-through to
%                the UK rate, so only the part of the UK move explained by the
%                ECB window is used; 'daily': the one-day change of the UK rate
%                on the ECB day, which also contains the other news of the day
%                ['fitted']
%   ecb_surprise EA-MPD measure of the ECB surprise, 'window:column' with window
%                'release', 'conference' or 'event' ['event:DE2Y']
%   uk_rate      column of data/derived/uk_yc_short_daily.csv, the Bank of England
%                gilt curve: 'gs1.0' the 1-year yield, 'gs0.5' six months ['gs1.0']
%   days         'all': every ECB decision day without an MPC announcement;
%                'before_mpc': only those followed by an MPC announcement within
%                NEAR days ['all']
%   near         days [10]
%   first_year, last_year   [1999, 2019]
%
%   X      n-by-2 [datenum, value]: the news of each ECB day, in the units of the
%          target factor (percentage points of the front short-sterling future)
%   info   .beta: UK rate per unit of ECB surprise on those days (with s.e., R2, n)
%          .kappa: UK rate per unit of target factor on the MPC announcements not
%          shared with the ECB (with s.e., n); .scale = beta / kappa; .days
%
% Units. One basis point of target factor moves the UK rate by KAPPA basis points
% by the London close on a day not shared with the ECB. The news of an ECB day is
% therefore its UK-rate move divided by KAPPA: BETA / KAPPA times the ECB surprise
% (fitted), or the one-day change of the UK rate divided by KAPPA (daily). On the
% days shared with the ECB nothing is added: the BoE window is already in the
% UK-MPD and UK rates do not respond to the ECB later that day.
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('measure', 'fitted', 'ecb_surprise', 'event:DE2Y', 'uk_rate', 'gs1.0', 'days', 'all', 'near', 10, 'first_year', 1999, 'last_year', 2019));
if ~any(strcmp(opt.measure, {'fitted', 'daily'})), error('uk_ecb_news:measure', 'measure must be ''fitted'' or ''daily'''); end
if ~any(strcmp(opt.days, {'all', 'before_mpc'})), error('uk_ecb_news:days', 'days must be ''all'' or ''before_mpc'''); end
wsheet = struct('release', 'Press Release Window', 'conference', 'Press Conference Window', 'event', 'Monetary Event Window');
tk = strsplit(opt.ecb_surprise, ':'); if numel(tk) ~= 2 || ~isfield(wsheet, tk{1}), error('uk_ecb_news:ecb', 'ecb_surprise: write ''window:column'''); end
xl = fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'); Ae = read_mpd_sheet(xl, 'Monetary Event Window', 'date'); ed = sort(Ae.dn(:));
Am = read_mpd_sheet(xl, wsheet.(tk{1}), 'date'); vm = Am.v(tk{2}); vm = vm(:); if all(~isfinite(vm)), error('uk_ecb_news:ecb', 'no column %s in the EA-MPD', tk{2}); end
se = nan(numel(ed), 1); [tf, loc] = ismember(ed, Am.dn(:)); se(tf) = vm(loc(tf));                      % ECB surprise, bp
E = uk_mpd(P); dd = E.dd(:); mpc = E.isMPC(:) & dd < datenum(2099, 1, 1); mpcd = sort(dd(mpc)); tb = 100 * E.T(:);
[ky, vy] = tseries(read_table_csv(fullfile(P.data, 'derived', 'uk_yc_short_daily.csv')), opt.uk_rate);
ue = daily_change(ky, vy, ed, 5, 100); um = daily_change(ky, vy, dd, 5, 100);                           % UK rate, bp, on ECB days and on UK-MPD days
ev = datevec(ed); gy = ev(:, 1) >= opt.first_year & ev(:, 1) <= opt.last_year; only = ~ismember(ed, mpcd);
nxt = arrayfun(@(t) min([mpcd(mpcd > t); Inf]) - t, ed); use = gy & only; if strcmp(opt.days, 'before_mpc'), use = use & nxt <= opt.near; end
% pass-through of the ECB surprise to the UK rate on the ECB days without an MPC announcement
ok = gy & only & isfinite(ue) & isfinite(se); [b, sb, e] = ols_hc(ue(ok), [ones(sum(ok), 1), se(ok)]);
info.beta = struct('b', b(2), 'se', sb(2), 'r2', 1 - sum(e .^ 2) / sum((ue(ok) - mean(ue(ok))) .^ 2), 'n', sum(ok));
% pass-through of the target factor to the UK rate on the MPC announcements not shared with the ECB
dv = datevec(dd); km = mpc & dv(:, 1) >= 1997 & dv(:, 1) <= opt.last_year & ~ismember(dd, ed) & isfinite(um) & isfinite(tb); [k2, sk] = ols_hc(um(km), [ones(sum(km), 1), tb(km)]);
info.kappa = struct('b', k2(2), 'se', sk(2), 'n', sum(km)); info.scale = b(2) / k2(2);
if strcmp(opt.measure, 'fitted'), val = info.scale * se; else, val = ue / k2(2); end
keep = use & isfinite(val); X = [ed(keep), val(keep) / 100]; info.days = sum(keep); info.opt = opt;
fprintf('UK news on ECB days (%s; %s; UK rate %s): %d days, %d-%d\n', opt.measure, opt.ecb_surprise, opt.uk_rate, info.days, opt.first_year, opt.last_year);
fprintf('  UK rate per bp of ECB surprise %.2f (%.2f), R2 %.2f, n=%d; UK rate per bp of target factor %.2f (%.2f), n=%d; one bp of ECB surprise counts as %.2f bp of target factor\n', ...
        b(2), sb(2), info.beta.r2, sum(ok), k2(2), sk(2), sum(km), info.scale);
tm = tb(mpc & dv(:, 1) >= opt.first_year & dv(:, 1) <= opt.last_year & isfinite(tb));
fprintf('  standard deviation per event: BoE target factor %.2f bp (%d announcements); news of an ECB day %.2f bp (%d days)\n', std(tm), numel(tm), 100 * std(X(:, 2)), size(X, 1));
end
