% ECB_CHANNEL  Is there a channel from the ECB to the Bank of England surprises on
% the days both decided? Choose the settings below, then press Run (F5).
%
% Part 1 prints five checks on the MPC announcements and opens two figures:
%   1. the calendar: shared days by the weekday on which the month starts, and
%      how long after the ECB the MPC decided in the other months
%   2. the correlation of the BoE window surprises with the ECB surprises of the
%      same day, with and without 6 November 2008
%   3. how stock prices, sterling and the 10-year gilt responded to the target
%      factor in the BoE window, on shared days and on other days
%   4. how much of the window surprise is in the one-day change of the 1-year
%      gilt yield and of the sterling index, and what the ECB surprises add
%   5. incomplete reaction: the response of the 1-year gilt yield, the sterling
%      index and the FTSE All-Share to the target factor at the close of the day
%      and of the next three days, on shared days and on other days (second
%      figure). The FTSE needs data/licensed/lseg_daily.csv and is skipped without it
% Part 2 estimates the target shock of Braun, Miranda-Agrippino and Saha (2025)
% from the events on ECB days twice: with the factor as published, and with the
% ECB surprises of the day taken out of it (opt.purge_ecb).
%
% Writes results/figures/uk_ecb_channel.png, uk_ecb_channel_days.png, results/output/uk_ecb_channel.csv and
% results/figures/uk_braun_target_ecb_purged.png (with _ev..., _no... as in
% braun_var_target_ecb.m). Part 2 takes about half a minute and needs
% data/licensed/bbg_lc61.csv.
clear opt ch mu
here = fileparts(mfilename('fullpath')); addpath(fullfile(here, 'matlab')); addpath(fullfile(here, 'matlab', 'util'));
mpf_setup();

%% 1. The five checks
ch.first_year  = 1997;
ch.last_year   = 2019;
ch.period      = [1999 2014];   % years of the within-period comparisons (123 of the 126 shared days)
ch.subperiod   = [2001 2007];   % check 5 is repeated on these years
ch.make_figure = true;          % write results/figures/uk_ecb_channel.png
ch.show_figure = true;          % open the figure in a window
ch.save_table  = true;          % write results/output/uk_ecb_channel.csv
S = uk_ecb_channel(ch);

%% 1b. Do UK markets hold back on shared days, waiting for the ECB?
% In the BoE window, at the close of the day and by the next close, on shared days and on other days; and the response to
% the ECB's own surprise. Writes results/figures/uk_ecb_muted.png and results/output/uk_ecb_muted.csv.
mu.first_year = 1999; mu.last_year = 2014;
mu.exclude    = {'2008-11-06'}; % dates left out of the shared days; {} = none
mu.ecb_surprise = 'event:DE2Y'; % EA-MPD 'window:column' of the ECB surprise
mu.make_figure = ch.make_figure; mu.show_figure = ch.show_figure; mu.save_table = ch.save_table;
Smu = uk_ecb_muted(mu);

%% 2. The proxy VAR with the ECB surprises taken out of the instrument
run_var = true;                 % false : part 1 only
opt.instrument = 'target';
opt.events     = 'decisions';   % 'decisions' : MPC announcements; 'all' : also the press conferences
opt.purge_ecb  = {'release:OIS_3M', 'event:DE2Y', 'event:DE10Y'};   % EA-MPD 'window:column'; window 'release' (the decision),
                                % 'conference' or 'event' (both); the 3-month OIS rate, the 2-year and the 10-year Bund yields
opt.event_years   = [];         % [first last]: only events of these years, e.g. [1999 2014]; [] = all years
opt.exclude_years = [];         % years whose events are left out, e.g. 2008:2009; [] = none
opt.zero_months   = {};         % months with the instrument set to zero, e.g. {'200811'}
opt.bands  = 'bootstrap'; opt.levels = [68 90]; opt.bootstrap_draws = 1000;
opt.first_year = 1997; opt.last_year = 2019; opt.lags = 12; opt.horizon = 36;
opt.make_figure = false;        % the figure of each version with its bands
opt.show_figure = false; opt.save_table = true; opt.name = '';

if run_var
    tag = ''; ey = opt.event_years; xy = opt.exclude_years(:)';
    if ~isempty(ey), tag = sprintf('_ev%d_%d', ey(1), ey(end)); end
    if ~isempty(xy), tag = [tag '_no' strjoin(arrayfun(@num2str, xy, 'UniformOutput', false), '_')]; end
    fprintf('\n========== events on the day of an ECB decision: the factor without the ECB surprises of the day ==========\n');
    op = opt; op.ecb_days = 'only'; [Rp, outp] = uk_braun_var(op);
    fprintf('\n========== events on the day of an ECB decision: the factor as published ==========\n');
    oo = opt; oo.ecb_days = 'only'; oo.purge_ecb = {}; [Ro, outo] = uk_braun_var(oo);
    fprintf('\nrobust F on Bank Rate: as published %.1f, without the ECB surprises %.1f (%d events)\n', outo.F(1), outp.F(1), numel(outo.events_used));
    uk_braun_compare(Rp, Ro, {'without the ECB surprises of the day', 'factor as published'}, ...
        struct('name', ['uk_braun_target_ecb_purged' strrep(['_' opt.events], '_decisions', '') tag], 'show_figure', true, 'second_bands', false, ...
               'title', sprintf('Target shock from the events on ECB days: with and without the ECB surprises of the day%s', period_text(opt, ey, xy))));
end
