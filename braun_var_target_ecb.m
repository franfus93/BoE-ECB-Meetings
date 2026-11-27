% BRAUN_VAR_TARGET_ECB  The target shock of Braun, Miranda-Agrippino and Saha
% (2025) estimated twice: with the MPC events on the day of an ECB decision only,
% and with the other events only. Same VAR, same factors (those of the UK-MPD);
% only the events summed into the monthly instrument differ. Choose the settings
% below, then press Run (F5).
%
% The run prints the first-stage statistics and the responses of each version,
% opens a figure with the two sets of responses (each with its 68% band, the
% non-overlapping version also with its 90% band), and writes
%   results/figures/uk_braun_target_overlap.png
%   results/figures/uk_braun_target_all_ecb_drop_irf.png, ..._ecb_only_irf.png and the csv
%   tables in results/output
% It takes about half a minute. It needs data/licensed/bbg_lc61.csv.
% With opt.event_years = [1999 2014] both versions use only the events of those
% years, when 123 of the 126 shared days fell (the other three are in 2015, 2017
% and 2018); with opt.exclude_years (e.g. 2008:2009)
% the events of those years are left out. The VAR is always estimated over
% first_year-last_year; the file names end in _ev1999_2014, _no2008_2009.
% When the two banks met on the same day: run ecb_overlap.m.
clear opt
here = fileparts(mfilename('fullpath')); addpath(fullfile(here, 'matlab')); addpath(fullfile(here, 'matlab', 'util'));
mpf_setup();

%% 1. Events
opt.instrument = 'target';
opt.events     = 'all';         % 'all' : MPC announcements and press conferences, as in the paper
                                % 'decisions' : announcements only (like with like: almost all events on ECB days are announcements)
                                % 'conferences' : press conferences only (only two of them are on an ECB day, both in 2000)
opt.factors    = 'database';    % the factors published in the UK-MPD
opt.event_years   = [];         % [first last]: only events of these years, in both versions, e.g. [1999 2014], when 123
                                % of the 126 shared days fell (a comparison within the same period); [] = all years
opt.exclude_years = [];         % years whose events are left out of both versions, e.g. 2008:2009 (the crisis); [] = none
opt.zero_months   = {};         % months with the instrument set to zero in both versions, e.g. {'200811'}
                                % (the VAR is always estimated over first_year-last_year)

%% 2. Other settings, as in braun_var.m
opt.bands  = 'bootstrap';       % 'bootstrap' | 'robust'
opt.levels = [68 90];
opt.bootstrap_draws = 1000;
opt.first_year = 1997; opt.last_year = 2019; opt.lags = 12; opt.horizon = 36;
opt.sign_variable = '';         % '' : Bank Rate rises on impact
opt.ftse = 'end_of_month';      % 'end_of_month' : UK-MD; 'monthly_mean' : mean of daily closes

%% 3. Output
opt.make_figure = true;         % the figure of each version with its bands
opt.show_figure = false;        % open those two figures as well (the comparison figure always opens)
opt.save_table  = true;
opt.name = '';

%% Run
tag = ''; ey = opt.event_years; xy = opt.exclude_years(:)';
if ~isempty(ey), tag = sprintf('_ev%d_%d', ey(1), ey(end)); end
if ~isempty(xy), tag = [tag '_no' strjoin(arrayfun(@num2str, xy, 'UniformOutput', false), '_')]; end
fprintf('\n========== non-overlapping: events with no ECB decision on the same day ==========\n');
on = opt; on.ecb_days = 'drop'; [Rn, outn] = uk_braun_var(on);
fprintf('\n========== overlapping: events on the day of an ECB decision ==========\n');
oo = opt; oo.ecb_days = 'only'; [Ro, outo] = uk_braun_var(oo);
nn = sum(outn.instrument ~= 0); no_ = sum(outo.instrument ~= 0);
fprintf('\nevents used: non-overlapping %d announcements and %d press conferences; overlapping %d announcements and %d press conferences', sum(outn.mpc_used), sum(~outn.mpc_used), sum(outo.mpc_used), sum(~outo.mpc_used));
fprintf('\nnon-overlapping: %d events, %d months with a non-zero instrument, robust F %.1f on Bank Rate; overlapping: %d events, %d months, robust F %.1f\n', numel(outn.events_used), nn, outn.F(1), numel(outo.events_used), no_, outo.F(1));
uk_braun_compare(Rn, Ro, {sprintf('no ECB decision that day (%d events)', numel(outn.events_used)), sprintf('ECB decision the same day (%d events)', numel(outo.events_used))}, ...
    struct('name', ['uk_braun_target_overlap' strrep(['_' opt.events], '_all', '') tag], 'show_figure', true, 'second_bands', true, ...
           'title', sprintf('Target shock: MPC events with and without an ECB decision on the same day%s', period_text(opt, ey, xy))));
