% ECB_OVERLAP  When did the MPC decide on the same day as the ECB? A timeline of
% the MPC decisions, their day of the month and announcement time, and the
% number of shared days by year. Choose the settings below, then press Run (F5).
%
% The run prints the counts by year and a table of the timing of the decisions on
% ECB days and on other days (all years, and 1999-2014): day of the month, days
% left in the month, weekday, London announcement time.
%
% Two more figures: a shared day hour by hour (the MPC and ECB announcements and
% the measurement windows of the two databases), and the Bank of England and ECB
% surprises of each shared day (a timeline and a scatter).
%
% Last, the mean and the dispersion of the window surprises at each maturity on
% shared days and on other days (results/figures/uk_ecb_moments.png and its csv).
%
% Writes results/figures/uk_ecb_overlap.png and results/output/uk_ecb_overlap.csv
% and results/figures/uk_ecb_day_timeline.png, uk_ecb_overlap_surprises.png with its csv
% (one row per event, with weekday, day of the month and London time). ECB
% decision days: the dates of the EA-MPD.
clear opt
here = fileparts(mfilename('fullpath')); addpath(fullfile(here, 'matlab')); addpath(fullfile(here, 'matlab', 'util'));
mpf_setup();

opt.events      = 'decisions';  % 'decisions' : MPC announcements; 'all' : also the press conferences
opt.first_year  = 1997;
opt.last_year   = 2019;         % the UK-MPD runs to 2026
opt.make_figure = true;         % write results/figures/uk_ecb_overlap.png
opt.show_figure = true;         % open the figure in a window
opt.save_table  = true;         % write results/output/uk_ecb_overlap.csv

[T, S] = uk_ecb_overlap(opt);   % T: {year, events, on an ECB decision day, other days}; S: timing by group

%% A shared day hour by hour: the announcements and the measurement windows
uk_ecb_day_timeline(struct('make_figure', opt.make_figure, 'show_figure', opt.show_figure));   % writes results/figures/uk_ecb_day_timeline.png

%% The two surprises on the shared days: a timeline and a scatter
so.boe        = 'target';       % 'target' : target factor (bp of the front short-sterling future); 'FSScm1' : the front future itself
so.ecb_rate   = 'OIS_3M';       % EA-MPD column of the ECB surprise, e.g. 'OIS_1M', 'OIS_3M', 'OIS_1Y'
so.ecb_window = 'release';      % 'release' : the ECB decision; 'conference' : its press conference; 'event' : both
so.first_year = opt.first_year; so.last_year = opt.last_year;
so.make_figure = opt.make_figure; so.show_figure = opt.show_figure; so.save_table = opt.save_table;
Tsur = uk_ecb_overlap_surprises(so);   % {date, BoE surprise, ECB surprise}; writes results/figures/uk_ecb_overlap_surprises.png

%% Mean and dispersion of the surprises at each maturity: shared days and other days
mo.first_year = 1999;           % 1999: the ECB's first year, so both kinds of day exist throughout
mo.last_year  = opt.last_year;
mo.period     = [];             % [first last]: a second table on these years, e.g. [1999 2014]; [] = none
mo.exclude    = {};             % dates left out of a second set of columns for the shared days and of the tests,
                                % e.g. {'2008-11-06'}; {} = every announcement is used
mo.subperiods = {[1999 2000], [2001 2007], [2008 2014], [2015 2019]};   % standard deviations by sub-period
mo.figure_left = 'mean_abs';    % left panel of the figure: 'mean_abs' (mean absolute value) | 'mean'
mo.make_figure = opt.make_figure; mo.show_figure = opt.show_figure; mo.save_table = opt.save_table;
Smo = uk_ecb_moments(mo);       % one struct per sample and series; writes results/figures/uk_ecb_moments.png

%% The same for the days shared with the ECB against the baseline events
% Baseline: the events with no ECB decision earlier in the month and none the same day (95 in 1997-2019 with the press
% conferences). Writes results/figures/uk_ecb_moments_baseline.png and its csv.
mb = mo; mb.first_year = 1997; mb.events = 'all'; mb.comparison = 'baseline';
mb.exclude = {'2008-11-06'};    % a second set of columns for the shared days without these dates
mb.subperiods = {[1997 2000], [2001 2007], [2008 2014], [2015 2019]};
Smb = uk_ecb_moments(mb);
