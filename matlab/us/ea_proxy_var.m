function [R, out] = ea_proxy_var(opt)
% EA_PROXY_VAR  Monthly proxy VAR for the euro area, the counterpart of
% UK_BRAUN_VAR, with the option of leaving out the ECB decisions that fall on
% the day of a Bank of England decision.
%
% Seven monthly variables, as close as the data allow to those of Braun,
% Miranda-Agrippino and Saha (2025) for the United Kingdom: the 3-month
% interbank rate, the 1-year Bund yield, the CISS (the indicator of financial
% stress of the ECB, in place of a corporate spread), the Euro Stoxx 50, monthly
% GDP (interpolated), the HICP and the effective exchange rate of the euro; logs
% times 100 unless already in percentage points. Least squares, 12 lags,
% 2000:01 to 2019:12. A rate surprise of the EA-MPD (Altavilla et al. 2019),
% summed within the month, is the external instrument. The responses are to a
% shock of one standard deviation.
%
%   [R, out] = ea_proxy_var(opt), with the fields of OPT (defaults in brackets)
%   instrument   EA-MPD column used as instrument: 'OIS_1M', 'OIS_3M', 'OIS_6M',
%                'OIS_1Y', 'OIS_2Y', 'DE2Y', ... ['OIS_3M']; or one of the factors
%                of EA_FACTORS (Altavilla et al. 2019): 'target' (press release
%                window), 'timing', 'fg' or 'qe' (press conference window). With a
%                factor the option window is not used
%   window       'event': from before the decision to after the press conference;
%                'release': the decision; 'conference': the press conference ['event']
%   boe_days     'keep': every ECB decision; 'drop': only the ECB decisions with
%                no MPC announcement on the same day; 'only': only those on the
%                day of an MPC announcement ['keep']
%   zero_months  months in which the instrument is set to zero, e.g. {'200811'} [{}]
%   bands        'bootstrap' | 'robust' (see PROXY_VAR_RUN) ['bootstrap']
%   bootstrap_draws [1000], block_length [''], seed [7], levels [68 90]
%   sign_variable  'bund_1y' | 'short_rate': the variable that rises on impact
%                ['bund_1y': the monthly 3-month interbank rate hardly responds
%                to the surprises, with a first-stage F below 3, so its sign
%                cannot fix that of the shock]
%   first_year, last_year  sample [2000, 2019]; lags [12]; horizon [36]
%   make_figure [true], show_figure [false], save_table [true]
%   name         name of the output files ['' = built from the options]
%
%   R, out       as in PROXY_VAR_RUN; out.events_used, out.on_boe_day
%
% Output: results/figures/<name>_irf.png and results/output/<name>_irf.csv.
%
% On a shared day the MPC announces at 12:00 London time and the ECB at 12:45,
% so the ECB windows open after the MPC announcement.
%
% Needs data/licensed/ea_daily.csv (1-year Bund after 2016, CISS, Euro Stoxx 50),
% like the euro-area model of the pipeline.
if nargin < 1 || isempty(opt), opt = struct(); end
P = mpf_setup();
opt = set_defaults(opt, struct('instrument', 'OIS_3M', 'window', 'event', 'boe_days', 'keep', 'zero_months', {{}}, 'bands', 'bootstrap', ...
    'bootstrap_draws', 1000, 'block_length', [], 'seed', 7, 'levels', [68 90], 'sign_variable', 'bund_1y', 'first_year', 2000, 'last_year', 2019, ...
    'lags', 12, 'horizon', 36, 'make_figure', true, 'show_figure', false, 'save_table', true, 'name', ''));
sheets = struct('event', 'Monetary Event Window', 'release', 'Press Release Window', 'conference', 'Press Conference Window');
if ~isfield(sheets, opt.window), error('ea_proxy_var:window', 'window must be ''event'', ''release'' or ''conference'''); end
if ~any(strcmp(opt.boe_days, {'keep', 'drop', 'only'})), error('ea_proxy_var:boe', 'boe_days must be ''keep'', ''drop'' or ''only'''); end
zm = opt.zero_months; if ischar(zm), zm = {zm}; end
if iscell(zm), zm = cellfun(@str2double, zm); end
zm = zm(:)';
if any(~isfinite(zm)), error('ea_proxy_var:zero', 'zero_months: write the months as ''yyyymm'', e.g. {''200811''}'); end

% ---- monthly variables ----
ym = ym_range(opt.first_year, 1, opt.last_year, 12);
M = read_table_csv(fullfile(P.derived, 'ea_md.csv'));
flic = fullfile(P.licensed, 'ea_daily.csv');
if ~exist(flic, 'file'), error('ea_proxy_var:licensed', 'data/licensed/ea_daily.csv is missing (1-year Bund after 2016, CISS, Euro Stoxx 50): see data/README.md'); end
L = read_table_csv(flic); J = read_jk(P);
r3 = lookup_ym(M.ym, tcol(M, 'IRT3M_EACC'), ym);
r1 = lookup_ym(J.ym, J.get('de1y_haver'), ym); [k, v] = tseries(L, 'de1y'); b1 = month_mean(k, v, ym); g = ym > 201612 | ~isfinite(r1); r1(g) = b1(g);   % as in the euro-area model of the pipeline
[k, v] = tseries(L, 'ciss'); ci = month_mean(k, v, ym);
[k, v] = tseries(L, 'sx5e'); sx = 100 * log(month_mean(k, v, ym));
gdp = lookup_ym(M.ym, tcol(M, 'gdp'), ym);                            % already 100 times the log
hicp = lookup_ym(M.ym, 100 * log(tcol(M, 'HICPOV_EA')), ym);
[kd, vd] = ecb_effective_euro(P); fx = month_mean(kd, 100 * vd, ym);
names = {'3-month interbank rate', '1-year Bund yield', 'CISS', 'Euro Stoxx 50', 'GDP', 'HICP', 'Euro effective index'};
units = {'pp', 'pp', 'index', '%', '%', '%', '%'};
Y = [r3, r1, ci, sx, gdp, hicp, fx];
bad = find(any(~isfinite(Y), 1));
if ~isempty(bad), error('ea_proxy_var:data', 'missing months in %d-%d for: %s', opt.first_year, opt.last_year, strjoin(names(bad), ', ')); end
p = opt.lags;

% ---- instrument: the surprise of the chosen ECB decisions, summed within the month ----
isfac = any(strcmp(lower(opt.instrument), {'target', 'timing', 'fg', 'qe'}));
if isfac
    [Fe, fi] = ea_factors(P); ad = Fe.dates; f = Fe.(lower(opt.instrument)); opt.window = 'conference'; if strcmpi(opt.instrument, 'target'), opt.window = 'release'; end
    fprintf('ECB factors: target from %d decisions (%.0f%% of the variance of the press-release surprises), timing, forward guidance and QE from %d (%.0f%% of the press-conference surprises)\n', ...
        fi.release_decisions, 100 * fi.target_share, fi.conference_decisions, 100 * fi.conference_share);
else
    A = read_mpd_sheet(fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'), sheets.(opt.window), 'date'); ad = A.dn(:);
    if ~any(strcmp(A.hdr, opt.instrument)), error('ea_proxy_var:instrument', 'instrument ''%s'' is not a column of the EA-MPD', opt.instrument); end
    f = A.v(opt.instrument); f = f(:);
end
E = uk_mpd(P); boe = ismember(ad, E.dd(E.isMPC(:)));
insample = isfinite(f) & ad >= datenum(opt.first_year, 1, 1) & ad <= datenum(opt.last_year, 12, 31);
use = insample;
if strcmp(opt.boe_days, 'drop'), use = use & ~boe; elseif strcmp(opt.boe_days, 'only'), use = use & boe; end
if ~any(use), error('ea_proxy_var:noevents', 'no event is left: check the sample and the option boe_days'); end
m = month_sum(ad(use), f(use), ym);
m(ismember(ym, zm)) = 0;
fprintf('ECB decisions in the EA-MPD with %s, %d-%d: %d; on the day of an MPC announcement: %d\n', opt.instrument, opt.first_year, opt.last_year, sum(insample), sum(insample & boe));
fprintf('instrument: %s over the %s window, %d decisions (boe_days = ''%s''), %d months with a non-zero value', opt.instrument, opt.window, sum(use), opt.boe_days, sum(m(p + 1:end) ~= 0));
if ~isempty(zm), fprintf('; set to zero in %s', strjoin(arrayfun(@(x) sprintf('%d', x), zm, 'UniformOutput', false), ', ')); end
fprintf('\n');

% ---- the variable that rises on impact ----
sv = opt.sign_variable; if isempty(sv), sv = 'bund_1y'; end
js = find(strcmp(sv, {'short_rate', 'bund_1y'}), 1);
if isempty(js), error('ea_proxy_var:sign', 'sign_variable must be ''short_rate'' or ''bund_1y'''); end

% ---- names of the output, title and footnote ----
name = opt.name;
if isempty(name)
    name = sprintf('ea_proxy_%s_%s', lower(opt.instrument), opt.window);
    if ~strcmp(opt.boe_days, 'keep'), name = [name '_boe_' opt.boe_days]; end
    if ~isempty(zm), name = [name '_zero' sprintf('_%d', zm)]; end
    if ~strcmp(opt.bands, 'bootstrap'), name = [name '_' opt.bands]; end
    if opt.first_year ~= 2000 || opt.last_year ~= 2019, name = sprintf('%s_%d_%d', name, opt.first_year, opt.last_year); end
end
switch opt.boe_days
    case 'drop', flt = ' with no MPC announcement on the same day';
    case 'only', flt = ' on the day of an MPC announcement';
    otherwise,   flt = '';
end
wt = struct('event', 'from the decision to the end of the press conference', 'release', 'around the decision', 'conference', 'around the press conference');
zt = ''; if ~isempty(zm), zt = sprintf(' The instrument is set to zero in %s.', strjoin(arrayfun(@(x) sprintf('%d', x), zm, 'UniformOutput', false), ', ')); end
ilab = strrep(opt.instrument, '_', ' '); if isfac, fl = struct('target', 'target factor', 'timing', 'timing factor', 'fg', 'forward-guidance factor', 'qe', 'QE factor'); ilab = fl.(lower(opt.instrument)); end
S = struct('js', js, 'lags', p, 'horizon', opt.horizon, 'bands', opt.bands, 'levels', opt.levels, 'bootstrap_draws', opt.bootstrap_draws, 'block_length', opt.block_length, ...
    'seed', opt.seed, 'shock', [ilab ' surprise'], 'name', name, 'make_figure', opt.make_figure, 'show_figure', opt.show_figure, 'save_table', opt.save_table);
S.names = names; S.units = units;
S.title = sprintf('Euro area: shock identified with the %s surprise, proxy VAR, %d-%d', ilab, opt.first_year, opt.last_year);
S.foot = sprintf(['Responses to a shock of one standard deviation. VAR in the 3-month interbank rate, the 1-year Bund yield, the CISS, the Euro Stoxx 50, monthly GDP, the HICP and the ' ...
    'effective exchange rate of the euro: %d lags, least squares, %d-%d. External instrument: the %s surprise of the EA-MPD %s, summed within the month, over the %d ECB decisions%s.%s'], ...
    p, opt.first_year, opt.last_year, ilab, wt.(opt.window), sum(use), flt, zt);
[R, out] = proxy_var_run(Y, ym, m, S);
out.opt = opt; out.events_used = ad(use); out.on_boe_day = boe(use);
end
