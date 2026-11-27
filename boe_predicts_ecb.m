% BOE_PREDICTS_ECB  Do the surprises of the Bank of England predict those of the
% ECB on the days when both decide? Choose the settings below, then press Run (F5).
%
% On a shared day the MPC announces at 12:00 London time and the ECB 45 minutes
% later (decision at 12:45, press conference at 13:30 London time). The run
% regresses the ECB surprise of the day, in each of its windows, on the UK
% surprise of the same day, and prints
%   A. the regressions on the UK target, path and QE factors;
%   B. the same on the UK asset moves in the MPC window;
%   C. A without the largest UK target surprise;
%   D. rank correlations, which one large observation cannot produce;
%   E. the comparison with UK decisions on other days, paired with the next ECB
%      decision and with the previous one (which they cannot have caused);
%   F. whether large UK surprises are followed by large ECB surprises.
% p-value: robust Wald test that the UK surprises do not predict the ECB series
% (* below 0.10, ** below 0.05, *** below 0.01).
% It writes results/output/uk_boe_predicts_ecb.csv and takes a few seconds.
clear opt
addpath(fullfile(fileparts(mfilename('fullpath')), 'matlab', 'util'));
mpf_setup();

opt.events     = 'decisions';      % 'decisions' : MPC announcements; 'all' : also the press conferences
opt.first_year = 1999;             % the ECB decides from January 1999
opt.last_year  = 2019;
opt.ecb_series = {'OIS_1M', 'OIS_3M', 'OIS_1Y', 'OIS_2Y', 'DE2Y', 'DE10Y', 'STOXX50', 'EURUSD'};   % EA-MPD columns to be predicted
opt.drop_dates = {'2008-10-08'};   % the coordinated cut: the two central banks announced at the same moment.
                                   % {'2008-10-08', '2008-11-06'} also leaves out the UK cut of 150 basis points
opt.max_gap    = 35;               % test E: largest distance in days between a UK decision and the ECB decision paired with it
opt.save_table = true;             % write the csv table

out = uk_boe_predicts_ecb(opt);
% out.p, out.r2: tests A and B (ECB series in rows, the three ECB windows in columns, A and B in pages)
% out.p_without_largest: C; out.rank_corr: D; out.p_other_days: E; out.size_t: F
