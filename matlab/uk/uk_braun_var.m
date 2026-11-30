function [R, out] = uk_braun_var(opt)
% UK_BRAUN_VAR  Monthly proxy VAR of Braun, Miranda-Agrippino and Saha (2025,
% section 4), with the option of leaving out the events that fall on the day of
% an ECB decision.
%
% The model of the paper: seven monthly variables (Bank Rate, the 1-year gilt
% yield, the investment-grade non-financial corporate spread, the FTSE
% All-Share, monthly GDP, the CPI and the sterling effective index; logs times
% 100 unless already in percentage points), 12 lags, least squares, 1997:01 to
% 2019:12. A factor of the UK-MPD (target, path or QE), summed within the month,
% is the external instrument (Mertens and Ravn 2013; Stock and Watson 2018).
% The responses are to a shock of one standard deviation.
%
%   [R, out] = uk_braun_var(opt), with the fields of OPT (defaults in brackets)
%   instrument   'target' | 'path' | 'qe': the factor used as instrument ['target'];
%                or one of two parts of the window surprise of the short-sterling
%                futures: 'level', the fourth future (the rate expected about a
%                year ahead); 'timing', the front future net of the fourth, the
%                residual of a regression on it over the events of
%                first_year-last_year: a surprise about when the rate changes
%                that leaves the year-ahead rate where it was;
%                or the window change of the pound in the UK-MPD: 'sterling_usd',
%                dollars per pound, 'sterling_eur', euros per pound (from 1999).
%                With these the default sign_variable is 'sterling'
%   events       'all': MPC announcements and press conferences, as in the paper;
%                'decisions': MPC announcements only; 'conferences': press
%                conferences only ['all']
%   event_years  [first last]: only the events of these years, e.g. [1999 2014],
%                when 123 of the 126 shared days of 1997-2019 fell (the other three
%                are in 2015, 2017 and 2018) []
%   exclude_years  years whose events are left out, e.g. 2008:2009 []
%                (with both, the VAR is still estimated over first_year-last_year)
%   ecb_days     'keep': every event, as in the paper; 'drop': only the events
%                with no ECB decision on the same day; 'only': only the events
%                on the day of an ECB decision ['keep']
%   only_dates   only the events on these days are used, 'yyyy-mm-dd' or datenum,
%                e.g. the output of ECB_RATE_CHANGES; drop_dates: the events on
%                these days are left out. Both apply on top of the other filters,
%                and the name of the output files ends in _sel [{}, {}]
%   jk_split     the "poor man's sign restriction" of Jarocinski and Karadi (2020):
%                'policy': only the events at which the rate surprise and the
%                stock price moved in opposite directions in the window;
%                'information': only those at which they moved the same way;
%                '' = all events ['']. jk_stock: the UK-MPD stock index, '.FTAS'
%                (All-Share), '.FTMC' (FTSE 250) or '.FTSE' (FTSE 100) ['.FTAS'].
%                jk_rate: the rate surprise whose sign is compared, 'factor' (the
%                instrument itself) or a UK-MPD column such as 'FSScm1' ['factor'].
%                Events with a zero or missing stock move are in neither group
%   custom_events  another event series in place of the UK-MPD factor: an n-by-2
%                matrix [datenum, value], e.g. the ECB surprises on some days. It
%                is summed within the month like the factor; the filters on the
%                UK-MPD events (events, ecb_days, only_dates, ...) do not apply,
%                first_year-last_year and zero_months do. Give the output a name
%                with the option name [[]]
%   extra_events   events of another series added to the instrument on top of the
%                UK-MPD events: an n-by-2 matrix [datenum, value] in the units of
%                the factor, e.g. the UK-rate news of the ECB decision days
%                (UK_ECB_NEWS). Summed within the month with the factor; limited
%                to first_year-last_year and by zero_months [[]]
%   zero_months  months in which the instrument is set to zero, e.g. {'200811'} [{}]
%   purge_ecb    ECB surprises of the same day taken out of the factor on the days
%                of an ECB decision: a cell array of 'window:column' of the EA-MPD,
%                window 'release', 'conference' or 'event', e.g.
%                {'release:OIS_3M', 'event:DE2Y', 'event:DE10Y'}. The factor of those
%                events is replaced by the residual of its regression on them (its
%                mean is kept); the other events are untouched [{}]
%   factors      'database': the factors published in the UK-MPD; 'no_ecb_days':
%                the factors re-extracted (UK_FACTORS) from the events that are not
%                on the day of an ECB decision, so that those days shape neither the
%                factors nor the instrument; 'all_events': re-extracted from every
%                event, a check that the re-extraction reproduces the database;
%                'daily': extracted in the same way from the changes of the
%                same seven rates over the whole day of each event
%                (UK_DAILY_SURPRISES), not from the 30-minute window
%                ['database']
%   bands        'bootstrap': moving-block bootstrap of the VAR residuals and the
%                instrument (Jentsch and Lunsford 2019). The bands are the
%                bootstrap percentiles, moved so that the bootstrap median is on
%                the estimate. No variable is used to normalise the responses,
%                and the uncertainty of the VAR coefficients is included.
%                'robust': weak-instrument-robust sets by Anderson-Rubin
%                inversion, horizon by horizon. They are sets for the response
%                relative to the impact response of the sign variable, so that
%                variable has no band on impact; the VAR dynamics are taken as
%                given ['bootstrap']
%   bootstrap_draws  number of bootstrap samples [1000]; block_length: months
%                per block ['' = 5.03 * T^(1/4), rounded]; seed [7]
%   levels       coverage of the two bands, in per cent [68 90]
%   system       'baseline': the seven variables of the paper's section 4; 'qe':
%                the 10-year gilt yield in place of Bank Rate, the system of the
%                paper's online appendix for the QE factor (Figure D.5)
%                ['' = 'qe' with the QE factor, 'baseline' otherwise]
%   add_oil      true: the oil price of the UK-MD (log times 100) is added to the VAR
%                as an eighth variable, the classic remedy for a price puzzle
%                [false]. cpi_series: the UK-MD price index, 'CPI_ALL' or
%                'CPI_EX_ENER' (without energy) ['CPI_ALL']
%   ftse         'end_of_month': the FTSE All-Share of the UK-MD, the closing value of the
%                month; 'monthly_mean': the mean of the daily closes of the month
%                (data/licensed/lseg_daily.csv) ['end_of_month']
%   sign_variable  'bank_rate' | 'gilt_1y' | 'gilt_10y' | 'sterling': the variable that rises on impact
%                ['' = Bank Rate for the target factor, the 1-year yield for the
%                path factor, the 10-year yield for the QE factor]
%   first_year, last_year  sample [1997, 2019]; lags [12]; horizon [36]
%   make_figure [true], show_figure [false], save_table [true]
%   name         name of the output files ['' = built from the options]
%
%   R.irf        (horizon+1)-by-7 responses; R.lo, R.hi: band edges, one page
%                per level (-Inf and Inf where a robust set is unbounded);
%                R.boot_lo, R.boot_hi, R.boot_median: the bootstrap percentiles as
%                they come
%   R.names, R.units, R.h
%   out          instrument series, first-stage statistics, events used, VAR data
%
% Output: results/figures/<name>_irf.png and results/output/<name>_irf.csv.
%
% The bootstrap bands are valid when the instrument is strong. The scaling to a
% shock of one standard deviation divides by a quantity that sampling noise
% inflates, so the bootstrap responses are closer to zero than the estimate,
% and the unmoved percentiles can leave the estimate outside; the run prints
% the size of the gap for the sign variable. The robust sets
% remain valid when it is weak, but they are wide, or unbounded, when the
% covariance of the instrument with the residual of the sign variable is not
% clearly different from zero. The run prints the first-stage F and the month
% that weighs most in that covariance. The paper adjusts the sets of Montiel
% Olea, Stock and Watson (2021) to a unit-standard-deviation shock without
% giving the details, so the bands here need not coincide with its Figure 5.
%
% Needs data/licensed/bbg_lc61.csv (the corporate spread after 2016).
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('instrument', 'target', 'events', 'all', 'ecb_days', 'keep', 'zero_months', {{}}, 'only_dates', {{}}, 'drop_dates', {{}}, 'jk_split', '', 'jk_stock', '.FTAS', 'jk_rate', 'factor', 'add_oil', false, 'cpi_series', 'CPI_ALL', 'custom_events', [], 'extra_events', [], 'purge_ecb', {{}}, 'event_years', [], 'exclude_years', [], 'factors', 'database', 'bands', 'bootstrap', ...
    'bootstrap_draws', 1000, 'block_length', [], 'seed', 7, ...
    'levels', [68 90], 'system', '', 'ftse', 'end_of_month', 'sign_variable', '', 'first_year', 1997, 'last_year', 2019, 'lags', 12, 'horizon', 36, ...
    'make_figure', true, 'show_figure', false, 'save_table', true, 'name', ''));
key = lower(opt.instrument);
fx = any(strcmp(key, {'sterling_usd', 'sterling_eur'}));
if ~any(strcmp(key, {'target', 'path', 'qe', 'level', 'timing', 'sterling_usd', 'sterling_eur'})), error('uk_braun_var:instrument', 'instrument must be ''target'', ''path'', ''qe'', ''level'', ''timing'', ''sterling_usd'' or ''sterling_eur'''); end
if ~any(strcmp(opt.events, {'all', 'decisions', 'conferences'})), error('uk_braun_var:events', 'events must be ''all'', ''decisions'' or ''conferences'''); end
if ~any(strcmp(opt.ecb_days, {'keep', 'drop', 'only'})), error('uk_braun_var:ecb', 'ecb_days must be ''keep'', ''drop'' or ''only'''); end
if ~any(strcmp(opt.factors, {'database', 'no_ecb_days', 'all_events', 'daily'})), error('uk_braun_var:factors', 'factors must be ''database'', ''no_ecb_days'', ''all_events'' or ''daily'''); end
if strcmp(opt.factors, 'no_ecb_days') && strcmp(opt.ecb_days, 'only'), error('uk_braun_var:factors', 'factors = ''no_ecb_days'' has no factor on the days of an ECB decision: ecb_days cannot be ''only'''); end
zm = opt.zero_months; if ischar(zm), zm = {zm}; end
if iscell(zm), zm = cellfun(@str2double, zm); end
zm = zm(:)';
if any(~isfinite(zm)), error('uk_braun_var:zero', 'zero_months: write the months as ''yyyymm'', e.g. {''200811''}'); end

% ---- monthly variables ----
U = read_ukmd(fullfile(P.data, 'UKMD', 'UKMD_March_2026', 'raw_uk_md.csv'));
try
    spr = uk_corp_spread(P, U.ym);
catch err
    error('uk_braun_var:spread', 'the corporate spread could not be built; it needs data/licensed/bbg_lc61.csv (%s)', err.message);
end
sys = opt.system; if isempty(sys), if strcmp(key, 'qe'), sys = 'qe'; else, sys = 'baseline'; end, end
if ~any(strcmp(sys, {'baseline', 'qe'})), error('uk_braun_var:system', 'system must be ''baseline'' or ''qe'''); end
if strcmp(sys, 'qe'), r1 = U.get('BGS_10yrs_yld'); n1 = '10-year gilt yield'; else, r1 = U.get('BANK_RATE'); n1 = 'Bank Rate'; end
names = {n1, '1-year gilt yield', 'Corporate spread', 'FTSE All-Share', 'GDP', 'Consumer prices', 'Sterling index'};
units = {'pp', 'pp', 'pp', '%', '%', '%', '%'};
switch opt.ftse
    case 'end_of_month', ftse = U.get('FTSE_ALL');
    case 'monthly_mean'
        [kf, vf] = tseries(read_table_csv(fullfile(P.licensed, 'lseg_daily.csv')), '.FTAS|TRDPRC_1'); okf = isfinite(vf);
        ftse = month_mean(kf(okf), vf(okf), U.ym(:)); ftse(ftse == 0) = NaN;
    otherwise, error('uk_braun_var:ftse', 'ftse must be ''end_of_month'' or ''monthly_mean''');
end
Yall = [r1, U.get('YIELD_1'), spr, 100 * log(ftse(:)), 100 * log(U.get('REALGDP')), ...
        100 * log(U.get(opt.cpi_series)), 100 * log(U.get('GBP_BROAD'))];
if ~strcmp(opt.cpi_series, 'CPI_ALL'), names{6} = sprintf('Consumer prices (%s)', strrep(opt.cpi_series, '_', ' ')); end
if opt.add_oil, Yall = [Yall, 100 * log(U.get('OIL_PRICE'))]; names{end + 1} = 'Oil price'; units{end + 1} = '%'; end
sel = U.dn >= datenum(opt.first_year, 1, 1) & U.dn <= datenum(opt.last_year, 12, 1);
Y = Yall(sel, :); ym = U.ym(sel); ym = ym(:);
bad = find(any(~isfinite(Y), 1));
if ~isempty(bad), error('uk_braun_var:data', 'missing months in %d-%d for: %s', opt.first_year, opt.last_year, strjoin(names(bad), ', ')); end
p = opt.lags;

% ---- instrument: the factor of the chosen events, summed within the month ----
E = uk_mpd(P); dd = E.dd(:); isMPC = E.isMPC(:);
A = read_mpd_sheet(fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'), 'Monetary Event Window', 'date');
ecb = ismember(dd, A.dn(:));
switch opt.factors
    case 'database'
        F = struct('target', E.T(:), 'path', E.P(:), 'qe', E.Q(:));
    otherwise                                       % re-extracted from the window surprises
        ext = dd < datenum(2100, 1, 1); if strcmp(opt.factors, 'no_ecb_days'), ext = ext & ~ecb; end
        fo = struct(); if strcmp(opt.factors, 'daily'), fo.surprises = uk_daily_surprises(E, P); end   % daily changes in place of the window
        [Fx, finfo] = uk_factors(E, ext, fo); F = struct('target', Fx(:, 1), 'path', Fx(:, 2), 'qe', Fx(:, 3));
        g = all(isfinite(Fx), 2); c = corr([Fx(g, :), E.T(g), E.P(g), E.Q(g)]);
        fprintf('factors re-extracted from %d events (%s): correlation with the database factors on them: target %.3f, path %.3f, QE %.3f\n', ...
                finfo.events, strrep(opt.factors, '_', ' '), c(1, 4), c(2, 5), c(3, 6));
        if strcmp(opt.factors, 'no_ecb_days') && strcmp(opt.ecb_days, 'keep'), fprintf('(no factor on the days of an ECB decision: those events are left out of the instrument)\n'); end
end
if any(strcmp(key, {'level', 'timing'}))
    x1 = E.col('FSScm1'); x1 = x1(:); x4 = E.col('FSScm4'); x4 = x4(:); kk = isfinite(x1) & isfinite(x4) & dd >= datenum(opt.first_year, 1, 1) & dd <= datenum(opt.last_year, 12, 31);
    bt = [ones(sum(kk), 1), x4(kk)] \ x1(kk);
    if strcmp(key, 'level'), f = x4; else, f = x1 - bt(1) - bt(2) * x4; fprintf('timing component: front future minus %.2f times the fourth future (%d events)\n', bt(2), sum(kk)); end
elseif strcmp(key, 'sterling_usd')
    f = E.col('GBP='); f = f(:);            % dollars per pound: up = the pound appreciates
elseif strcmp(key, 'sterling_eur')
    f = -E.col('EURGBP='); f = f(:);        % the UK-MPD quotes pounds per euro
else
    f = F.(key);
end
itx = struct('target', 'target factor', 'path', 'path factor', 'qe', 'qe factor', 'level', 'level part of the futures surprise', 'timing', 'timing part of the futures surprise', ...
    'sterling_usd', 'window change of the pound against the dollar', 'sterling_eur', 'window change of the pound against the euro'); itx = itx.(key);
insample = isfinite(f) & dd >= datenum(opt.first_year, 1, 1) & dd <= datenum(opt.last_year, 12, 31);
if strcmp(opt.events, 'decisions'), insample = insample & isMPC; elseif strcmp(opt.events, 'conferences'), insample = insample & ~isMPC; end
dvy = datevec(dd); evy = dvy(:, 1); ey = opt.event_years; xy = opt.exclude_years(:)';
if ~isempty(ey), insample = insample & evy >= ey(1) & evy <= ey(end); end
if ~isempty(xy), insample = insample & ~ismember(evy, xy); end
use = insample;
if strcmp(opt.ecb_days, 'drop'), use = use & ~ecb; elseif strcmp(opt.ecb_days, 'only'), use = use & ecb; end
od = to_datenum(opt.only_dates); xd = to_datenum(opt.drop_dates);
if ~isempty(od), use = use & ismember(dd, od); end
if ~isempty(xd), use = use & ~ismember(dd, xd); end
jk = opt.jk_split; jkt = '';
if ~isempty(jk)
    if ~any(strcmp(jk, {'policy', 'information'})), error('uk_braun_var:jk', 'jk_split must be '''', ''policy'' or ''information'''); end
    st = E.col(opt.jk_stock); st = st(:); if all(~isfinite(st)), error('uk_braun_var:jk', 'jk_stock: no column %s in the UK-MPD', opt.jk_stock); end
    if strcmp(opt.jk_rate, 'factor'), rt = f; else, rt = E.col(opt.jk_rate); rt = rt(:); if all(~isfinite(rt)), error('uk_braun_var:jk', 'jk_rate: no column %s in the UK-MPD', opt.jk_rate); end, end
    pr = sign(rt) .* sign(st); opp = pr < 0; same = pr > 0;
    fprintf('poor man''s sign restriction (%s against %s) on the %d selected events: %d policy (opposite directions), %d information (same direction), %d in neither group\n', ...
            opt.jk_rate, opt.jk_stock, sum(use), sum(use & opp), sum(use & same), sum(use & ~opp & ~same));
    if strcmp(jk, 'policy'), use = use & opp; jkt = 'at which the rate surprise and the stock price moved in opposite directions'; else, use = use & same; jkt = 'at which the rate surprise and the stock price moved the same way'; end
end
if ~any(use), error('uk_braun_var:noevents', 'no event is left: check the sample and the options events and ecb_days'); end
dvu = datevec(dd); use = use & ~ismember(100 * dvu(:, 1) + dvu(:, 2), zm);      % events in the months set to zero are not used
pg = opt.purge_ecb; if ischar(pg), pg = {pg}; end
if ~isempty(pg)                                         % take the ECB surprises of the same day out of the factor
    wsheet = struct('release', 'Press Release Window', 'conference', 'Press Conference Window', 'event', 'Monetary Event Window');
    kp = find(use & ecb); Z = nan(numel(kp), numel(pg));
    for j = 1:numel(pg)
        tk = strsplit(pg{j}, ':'); if numel(tk) ~= 2 || ~isfield(wsheet, tk{1}), error('uk_braun_var:purge', 'purge_ecb: write ''window:column'', window ''release'', ''conference'' or ''event'''); end
        Aj = read_mpd_sheet(fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'), wsheet.(tk{1}), 'date'); vj = Aj.v(tk{2}); vj = vj(:);
        if all(~isfinite(vj)), error('uk_braun_var:purge', 'purge_ecb: no column %s in the EA-MPD', tk{2}); end
        [tfj, lj] = ismember(dd(kp), Aj.dn(:)); Z(tfj, j) = vj(lj(tfj));
    end
    okp = all(isfinite(Z), 2); Zc = Z(okp, :) - mean(Z(okp, :), 1); fp = f(kp(okp)); bp = [ones(sum(okp), 1), Zc] \ fp; fit = Zc * bp(2:end);
    fprintf('purge_ecb: %s factor of %d events on ECB days regressed on %s: R2 %.3f (%d events without the ECB surprises left as they are)\n', ...
            key, sum(okp), strjoin(pg, ', '), 1 - sum((fp - bp(1) - fit) .^ 2) / sum((fp - mean(fp)) .^ 2), sum(~okp));
    f(kp(okp)) = fp - fit;
end
m = month_sum(dd(use), f(use), ym);
ce = opt.custom_events;
if ~isempty(ce)
    cv = datevec(ce(:, 1)); ck = isfinite(ce(:, 2)) & cv(:, 1) >= opt.first_year & cv(:, 1) <= opt.last_year & ~ismember(100 * cv(:, 1) + cv(:, 2), zm);
    m = month_sum(ce(ck, 1), ce(ck, 2), ym); fprintf('custom_events: %d events of another series replace the UK-MPD factor in the instrument\n', sum(ck));
end
xe = opt.extra_events; nxe = 0;
if ~isempty(xe)
    xv = datevec(xe(:, 1)); xk = isfinite(xe(:, 2)) & xv(:, 1) >= opt.first_year & xv(:, 1) <= opt.last_year & ~ismember(100 * xv(:, 1) + xv(:, 2), zm); nxe = sum(xk);
    mx = month_sum(xe(xk, 1), xe(xk, 2), ym); cm = corr1(m(p + 1:end), mx(p + 1:end));
    fprintf('extra_events: %d events of another series added to the instrument (s.d. of the monthly sums: UK-MPD %.4f, extra %.4f; correlation %+.2f)\n', nxe, std(m(p + 1:end)), std(mx(p + 1:end)), cm);
    m = m + mx;
end
wtxt = sprintf('%d-%d', opt.first_year, opt.last_year); if ~isempty(ey), wtxt = sprintf('%d-%d', ey(1), ey(end)); end
if ~isempty(xy), wtxt = [wtxt ' except ' strjoin(arrayfun(@num2str, xy, 'UniformOutput', false), ', ')]; end
fprintf('UK-MPD events in %s (%s): %d (%d MPC announcements); on the day of an ECB decision: %d\n', wtxt, opt.events, ...
        sum(insample), sum(insample & isMPC), sum(insample & ecb));
fprintf('instrument: %s, %d events (ecb_days = ''%s''), %d months with a non-zero value', itx, sum(use), opt.ecb_days, sum(m(p + 1:end) ~= 0));
if ~isempty(zm), fprintf('; set to zero in %s', strjoin(arrayfun(@(x) sprintf('%d', x), zm, 'UniformOutput', false), ', ')); end
fprintf('\n');

% ---- the variable that rises on impact ----
sv = opt.sign_variable;
if isempty(sv)
    if fx, sv = 'sterling'; elseif strcmp(key, 'path'), sv = 'gilt_1y'; elseif strcmp(sys, 'qe'), sv = 'gilt_10y'; else, sv = 'bank_rate'; end
end
if strcmp(sys, 'qe'), svs = {'gilt_10y', 'gilt_1y'}; else, svs = {'bank_rate', 'gilt_1y'}; end
if strcmp(sv, 'sterling'), js = 7; else, js = find(strcmp(sv, svs), 1); end   % the sterling index is the seventh variable
if isempty(js), error('uk_braun_var:sign', 'with system ''%s'' sign_variable must be ''%s'', ''%s'' or ''sterling''', sys, svs{1}, svs{2}); end

% ---- names of the output, title and footnote ----
name = opt.name;
if isempty(name)
    name = sprintf('uk_braun_%s_%s', key, opt.events);
    if ~strcmp(opt.ecb_days, 'keep'), name = [name '_ecb_' opt.ecb_days]; end
    if ~strcmp(opt.factors, 'database'), name = [name '_fx_' opt.factors]; end
    if strcmp(opt.ftse, 'monthly_mean'), name = [name '_ftsemean']; end
    if strcmp(sys, 'qe') && ~strcmp(key, 'qe'), name = [name '_sys10y']; elseif strcmp(sys, 'baseline') && strcmp(key, 'qe'), name = [name '_sysbr']; end
    if ~isempty(zm), name = [name '_zero' sprintf('_%d', zm)]; end
    if ~isempty(pg), name = [name '_purged']; end
    if ~isempty(od) || ~isempty(xd), name = [name '_sel']; end
    if ~isempty(ce), name = [name '_custom']; end
    if ~isempty(xe), name = [name '_extra']; end
    if opt.add_oil, name = [name '_oil']; end
    if ~strcmp(opt.cpi_series, 'CPI_ALL'), name = [name '_' lower(opt.cpi_series)]; end
    if ~isempty(jk), name = [name '_jk' jk(1:min(end, 6))]; if ~strcmp(opt.jk_stock, '.FTAS'), name = [name '_' strrep(opt.jk_stock, '.', '')]; end, end
    if ~strcmp(opt.bands, 'bootstrap'), name = [name '_' opt.bands]; end
    if opt.first_year ~= 1997 || opt.last_year ~= 2019, name = sprintf('%s_%d_%d', name, opt.first_year, opt.last_year); end
    if ~isempty(ey), name = sprintf('%s_ev%d_%d', name, ey(1), ey(end)); end
    if ~isempty(xy), name = [name '_no' strjoin(arrayfun(@num2str, xy, 'UniformOutput', false), '_')]; end
end
evt = 'MPC announcements and press conferences'; if strcmp(opt.events, 'decisions'), evt = 'MPC announcements'; elseif strcmp(opt.events, 'conferences'), evt = 'press conferences'; end
if ~isempty(ey), evt = sprintf('%s of %d-%d', evt, ey(1), ey(end)); end
if ~isempty(xy), evt = [evt ' except those of ' strjoin(arrayfun(@num2str, xy, 'UniformOutput', false), ', ')]; end
switch opt.ecb_days
    case 'drop', flt = ' with no ECB decision on the same day';
    case 'only', flt = ' on the day of an ECB decision';
    otherwise,   flt = '';
end
zt = ''; if ~isempty(zm), zt = sprintf(' The instrument is set to zero in %s.', strjoin(arrayfun(@(x) sprintf('%d', x), zm, 'UniformOutput', false), ', ')); end
if ~isempty(jk), zt = [zt sprintf(' Poor man''s sign restriction (Jarocinski and Karadi 2020): only the events %s in the window (%s).', jkt, opt.jk_stock)]; end
if ~isempty(od) || ~isempty(xd), zt = [zt ' The events are further selected by date (only_dates, drop_dates).']; end
if ~isempty(xe), zt = [zt sprintf(' %d events of another series are added to the instrument (option extra_events).', nxe)]; end
if ~isempty(ce), zt = [zt sprintf(' The instrument is NOT the UK-MPD factor: it is another event series (%d events, option custom_events), summed within the month.', sum(ck))]; end
if ~isempty(pg), zt = [zt sprintf(' On the days of an ECB decision the factor is the residual of its regression on the ECB surprises of the day (EA-MPD: %s).', strjoin(pg, ', '))]; end
switch opt.factors
    case 'no_ecb_days', zt = [zt ' The factors are re-extracted from the UK-MPD window surprises of the events that are not on the day of an ECB decision (Swanson 2021 rotation, as in the paper).'];
    case 'all_events',  zt = [zt ' The factors are re-extracted from the UK-MPD window surprises of all events (Swanson 2021 rotation, as in the paper).'];
    case 'daily',       zt = [zt ' The factors are extracted from the changes of the same seven rates over the whole day of each event, not from the window (Swanson 2021 rotation, as in the paper).'];
end
S = struct('js', js, 'lags', p, 'horizon', opt.horizon, 'bands', opt.bands, 'levels', opt.levels, 'bootstrap_draws', opt.bootstrap_draws, 'block_length', opt.block_length, ...
    'seed', opt.seed, 'shock', key, 'name', name, 'make_figure', opt.make_figure, 'show_figure', opt.show_figure, 'save_table', opt.save_table);
S.names = names; S.units = units;
S.title = sprintf('United Kingdom: %s shock, proxy VAR of Braun, Miranda-Agrippino and Saha (2025), %d-%d', strrep(key, '_', ' '), opt.first_year, opt.last_year);
if strcmp(sys, 'qe'), v1 = 'the 10-year gilt yield'; else, v1 = 'Bank Rate'; end
S.foot = sprintf(['Responses to a shock of one standard deviation. VAR in ' v1 ', the 1-year gilt yield, the corporate spread, the FTSE All-Share, monthly GDP, the CPI and the sterling ' ...
    'effective index: %d lags, least squares, %d-%d. External instrument: the %s of the UK-MPD, summed within the month, over the %d %s%s.%s'], ...
    p, opt.first_year, opt.last_year, itx, sum(use), evt, flt, zt);
[R, out] = proxy_var_run(Y, ym, m, S);
out.opt = opt; out.events_used = dd(use); out.on_ecb_day = ecb(use); out.mpc_used = isMPC(use);
if ~isempty(ce), out.events_used = ce(ck, 1); out.on_ecb_day = ismember(ce(ck, 1), A.dn(:)); out.mpc_used = ismember(ce(ck, 1), dd(isMPC)); end
end

function d = to_datenum(x)
% dates given as 'yyyy-mm-dd' (one or a cell array) or as datenum
if isempty(x), d = []; elseif ischar(x), d = datenum(x, 'yyyy-mm-dd'); elseif iscell(x), d = cellfun(@(s) datenum(s, 'yyyy-mm-dd'), x); else, d = x; end
d = floor(d(:));
end
