% BRAUN_VAR  Settings file for the monthly proxy VAR of Braun, Miranda-Agrippino
% and Saha (2025, section 4), with the option of leaving out the days on which
% the Bank of England and the ECB both decided. Choose the settings below, then
% press Run (F5).
%
% The model of the paper: Bank Rate, the 1-year gilt yield, the corporate
% spread, the FTSE All-Share, monthly GDP, the CPI and the sterling effective
% index; 12 lags, least squares, 1997:01-2019:12; the target (or path) factor
% of the UK-MPD, summed within the month, as external instrument; responses to
% a shock of one standard deviation.
%
% The run prints the first-stage statistics and the responses, opens the figure
% of the impulse responses in a window, and writes
%   results/figures/<name>_irf.png   responses with the two bands
%   results/output/<name>_irf.csv    the same numbers
% It takes about ten seconds. It needs data/licensed/bbg_lc61.csv (see data/README.md).
clear opt
addpath(fullfile(fileparts(mfilename('fullpath')), 'matlab', 'util'));
mpf_setup();

%% 1. Instrument
opt.instrument = 'target';      % 'target' | 'path' | 'qe': the UK-MPD factor used as instrument
opt.events     = 'all';         % 'all'         : MPC announcements and press conferences, as in the paper
                                % 'decisions'   : MPC announcements only
                                % 'conferences' : press conferences only
opt.event_years   = [];         % [first last]: only events of these years, e.g. [1999 2014]; [] = all
opt.exclude_years = [];         % years whose events are left out, e.g. 2008:2009; [] = none
                                % (the VAR is always estimated over first_year-last_year)

%% 2. Days on which the Bank of England and the ECB both decided
% From 1999 to 2014 the two central banks usually met on the same Thursday, the
% ECB announcing 45 minutes after the MPC: 128 of the 346 UK-MPD events of
% 1997-2019 are on the day of an ECB decision (dates from the EA-MPD).
opt.factors    = 'database';    % 'database'    : the factors published in the UK-MPD
                                % 'no_ecb_days' : re-extracted from the events not on an ECB decision day (see braun_var_reextract.m)
opt.ecb_days   = 'keep';        % 'keep' : every event, as in the paper
                                % 'drop' : only the events with no ECB decision on the same day
                                % 'only' : only the events on the day of an ECB decision

%% 3. Months in which the instrument is set to zero
% November 2008 (the cut of 150 basis points) carries about 90% of the variance
% that the robust sets use to judge the instrument: with it the sets are very
% wide on one side, and the bootstrap bands asymmetric. {'200811'} leaves it out.
opt.zero_months = {};           % e.g. {'200811'} or {'200811', '200608'}

%% 4. Bands
opt.bands  = 'bootstrap';       % 'bootstrap' : moving-block bootstrap of the residuals and the instrument; the
                                %               responses are not normalised on any variable. The bands are the
                                %               bootstrap percentiles, moved so that their median is on the estimate
                                % 'robust'    : weak-instrument-robust sets (Anderson-Rubin inversion). They are
                                %               sets for the response relative to the impact response of Bank
                                %               Rate, which therefore has no band on impact
opt.levels = [68 90];           % coverage of the two bands, in per cent
opt.bootstrap_draws = 1000;     % bootstrap samples (about ten seconds)

%% 5. Sample and VAR
opt.first_year = 1997;
opt.last_year  = 2019;
opt.lags       = 12;
opt.horizon    = 36;            % months
opt.sign_variable = '';         % '' : Bank Rate rises on impact (the 1-year yield with path, the 10-year yield with QE)
                                % 'bank_rate' | 'gilt_1y' | 'gilt_10y' to choose
opt.system = '';                % '' : the paper's systems: 'baseline' (Bank Rate first), and with the QE factor 'qe'
                                %      (the 10-year gilt yield in place of Bank Rate, online appendix Figure D.5)
opt.ftse   = 'end_of_month';    % 'end_of_month' : the FTSE All-Share of the UK-MD; 'monthly_mean' : mean of daily closes

%% 6. Output
opt.make_figure = true;         % write results/figures/<name>_irf.png
opt.show_figure = true;         % open the figure in a window (false: only write the file)
opt.save_table  = true;         % write results/output/<name>_irf.csv
opt.name        = '';           % '' : built from the settings, e.g. uk_braun_target_all_ecb_drop

%% Run
[R, out] = uk_braun_var(opt);
% R.irf: responses (months in rows, the seven variables in columns); R.lo, R.hi: band edges, one page per level.
% out.F: first-stage robust F on the Bank Rate and the 1-year yield residuals; out.instrument: the monthly instrument.
