% EA_VAR  Settings file for a monthly proxy VAR of the euro area, the counterpart
% of braun_var.m, with the option of leaving out the ECB decisions that fall on
% the day of a Bank of England decision. Choose the settings below, then press
% Run (F5).
%
% The model: the 3-month interbank rate, the 1-year Bund yield, the CISS, the
% Euro Stoxx 50, monthly GDP, the HICP and the effective exchange rate of the
% euro; 12 lags, least squares, 2000:01-2019:12; a rate surprise of the EA-MPD,
% summed within the month, as external instrument; responses to a shock of one
% standard deviation.
%
% The run prints the first-stage statistics and the responses, opens the figure
% of the impulse responses in a window, and writes
%   results/figures/<name>_irf.png   responses with the two bands
%   results/output/<name>_irf.csv    the same numbers
% It takes about ten seconds. It needs data/licensed/ea_daily.csv (see data/README.md).
clear opt
addpath(fullfile(fileparts(mfilename('fullpath')), 'matlab', 'util'));
mpf_setup();

%% 1. Instrument
opt.instrument = 'OIS_3M';      % EA-MPD column: 'OIS_1M', 'OIS_3M', 'OIS_6M', 'OIS_1Y', 'OIS_2Y', 'DE2Y', ...
opt.window     = 'event';       % 'event'      : from before the decision to after the press conference
                                % 'release'    : the decision only
                                % 'conference' : the press conference only

%% 2. Days on which the ECB and the Bank of England both decided
% From 1999 to 2014 the two central banks usually met on the same Thursday, the
% MPC announcing at 12:00 London time and the ECB at 12:45: about half of the
% ECB decisions of 2000-2019 are on the day of an MPC announcement.
opt.boe_days   = 'keep';        % 'keep' : every ECB decision
                                % 'drop' : only the ECB decisions with no MPC announcement on the same day
                                % 'only' : only the ECB decisions on the day of an MPC announcement

%% 3. Months in which the instrument is set to zero
% The run names the month that weighs most in the first stage.
opt.zero_months = {};           % e.g. {'200811'}

%% 4. Bands
opt.bands  = 'bootstrap';       % 'bootstrap' : moving-block bootstrap of the residuals and the instrument; the bands are the
                                %               bootstrap percentiles, moved so that their median is on the estimate
                                % 'robust'    : weak-instrument-robust sets (Anderson-Rubin inversion), relative to the
                                %               impact response of the sign variable
opt.levels = [68 90];           % coverage of the two bands, in per cent
opt.bootstrap_draws = 1000;     % bootstrap samples

%% 5. Sample and VAR
opt.first_year = 2000;          % the monthly data start in January 2000
opt.last_year  = 2019;
opt.lags       = 12;
opt.horizon    = 36;            % months
opt.sign_variable = 'bund_1y';  % 'bund_1y'    : the 1-year Bund yield rises on impact
                                % 'short_rate' : the 3-month rate rises on impact (its first-stage F is below 3:
                                %                the sign of the shock is then not pinned down)

%% 6. Output
opt.make_figure = true;         % write results/figures/<name>_irf.png
opt.show_figure = true;         % open the figure in a window (false: only write the file)
opt.save_table  = true;         % write results/output/<name>_irf.csv
opt.name        = '';           % '' : built from the settings, e.g. ea_proxy_ois_3m_event_boe_drop

%% Run
[R, out] = ea_proxy_var(opt);
% R.irf: responses (months in rows, the seven variables in columns); R.lo, R.hi: band edges, one page per level.
% out.F: first-stage robust F on the residuals of the 3-month rate and the 1-year Bund; out.instrument: the monthly instrument.
