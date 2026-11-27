% FOMC_TAKEN_BACK  How much of the high-frequency surprise is still there at the
% close: the United States next to the United Kingdom. Choose the settings
% below, then press Run (F5).
%
% For scheduled FOMC statements, the change of Treasury yields (2, 5 and 10
% years) and of the dollar per euro over the whole day is regressed on the change
% of the same series in the 30-minute window of the US-MPD. A slope of one means
% the window move is still in the price at the close. The statements followed by
% the Chair's press conference, which starts after the window has closed, are
% compared with the others.
%
% The figure puts this next to the United Kingdom, where the MPC announcements
% on the day of an ECB decision are compared with those that have no ECB decision
% that day or earlier in the month (uk_ecb_taken_back).
%
% Writes results/figures/us_taken_back.png and results/output/us_taken_back.csv.
% It takes under a minute. Treasury yields and exchange rates need
% data/licensed/lseg_daily.csv; without it only the fitted 2-year yield is used.
clear opt
here = fileparts(mfilename('fullpath')); addpath(fullfile(here, 'matlab')); addpath(fullfile(here, 'matlab', 'util'));
mpf_setup();

opt.first_year  = 1997;
opt.last_year   = 2019;
opt.horizons    = [0 1 5];      % trading days after the statement; 0 = the close of the day
opt.compare_uk  = true;         % second panel with the United Kingdom
opt.uk_exclude  = {};           % dates left out of the UK shared days, e.g. {'2008-11-06'}
opt.make_figure = true; opt.show_figure = true; opt.save_table = true;
S = us_taken_back(opt);
