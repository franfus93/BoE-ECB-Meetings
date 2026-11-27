% ECB_SHARED_DAYS  What is different on the days when the Bank of England and the
% ECB both decide? Choose the settings below, then press Run (F5).
%
% From 1999 to 2014 the two central banks usually met on the same Thursday: the
% MPC announced at 12:00 UK time, the ECB 45 minutes later, with its press
% conference at 13:30. The run prints four tests:
%   1. the correlation of the UK and the ECB surprises on the shared days;
%   2. the same for the UK decisions on other days, paired with the ECB decision
%      of the same month (if they are correlated there too, the two banks respond
%      to common news whatever the day);
%   3. sterling in the window of the MPC announcement, against the euro and the
%      dollar: shared days against the others;
%   4. sterling over the whole day and the following days, and on the shared days
%      its split into the MPC window, the ECB window and the rest of the day.
% It opens a figure of the two sets of surprises and writes
%   results/figures/uk_ecb_shared_days.png
%   results/output/uk_ecb_shared_days.csv
% Test 4 needs data/licensed/lseg_daily.csv. The run takes a few seconds.
clear opt
addpath(fullfile(fileparts(mfilename('fullpath')), 'matlab', 'util'));
mpf_setup();

opt.events     = 'decisions';   % 'decisions' : MPC announcements; 'all' : also the press conferences
opt.first_year = 1999;          % the ECB decides from January 1999
opt.last_year  = 2019;          % 2007: the years in which shared and other days are about equally frequent
opt.ecb_window = 'event';       % ECB surprise measured over 'release' (the decision), 'conference' or 'event' (both)
opt.ecb_rates  = {'OIS_1M', 'OIS_3M', 'OIS_1Y', 'OIS_2Y'};   % euro-area surprises compared with the UK ones
opt.drop_dates = {};            % dates left out of every test, e.g. {'2008-11-06'} (the cut of 150 basis points)
opt.horizons   = [0 1 5 10 20]; % trading days after the decision, for test 4

opt.make_figure = true;         % write the figure
opt.show_figure = true;         % open it in a window
opt.save_table  = true;         % write the csv table

out = uk_ecb_shared_days(opt);
% out.corr_shared, out.corr_other: n, correlation, rank correlation, slope and t (UK series in rows, ECB rates in columns)
% out.window: test 3; out.daily and out.split: test 4; out.dates, out.shared, out.target: the events
