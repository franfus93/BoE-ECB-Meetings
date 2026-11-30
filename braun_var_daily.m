% BRAUN_VAR_DAILY  The factors rebuilt from daily movements: the target, path and
% QE factors extracted from the change of the same seven rates over the whole day
% of each Bank of England event, in place of the 30-minute window. Choose the
% settings below, then press Run (F5).
%
% On the days shared with the ECB about half of the window move of UK rates
% beyond a year is gone by the close. A factor built from the day's move measures
% what was left at the close, at the cost of holding everything else that moved
% rates that day, the ECB's own announcement included.
%
% Part 1 prints the loadings of the daily factors and compares each with the
% window factor of the UK-MPD on the days shared with the ECB, after an ECB
% decision earlier in the month and in the baseline (neither): correlation and
% slope of the daily factor on the window factor.
% Part 2 uses the window target factor and the daily target factor as the
% instrument in the proxy VAR of Braun, Miranda-Agrippino and Saha (2025), for
% the shared days, the baseline events and all events, prints the responses side
% by side and draws, for the shared days, the daily factor against the window
% factor, and for the daily factor, the shared days against the baseline.
%
% The four short rates are the forward rates of the Bank of England bank
% liability curve, read the day after the event (the curve of the day is taken
% before noon); the gilt yields are close to close. See uk_daily_surprises.
%
% Writes results/output/uk_daily_factor_check.csv and results/figures/
% uk_braun_daily_shared.png and uk_braun_daily_shared_baseline.png. Part 2 takes
% about four minutes and needs data/licensed/bbg_lc61.csv.
clear opt dc
here = fileparts(mfilename('fullpath')); addpath(fullfile(here, 'matlab')); addpath(fullfile(here, 'matlab', 'util'));
mpf_setup();

%% 1. The daily factors against the window factors
dc.first_year = 1997;
dc.last_year  = 2019;
dc.exclude    = {};             % dates left out of the shared days in the comparison, e.g. {'2008-11-06'}
dc.save_table = true;
S = uk_daily_factor_check(dc);

%% 2. The proxy VAR with the window factor and with the daily factor
run_var = true;                 % false : part 1 only
opt.instrument    = 'target';   % 'target' | 'path' | 'qe'
opt.events        = 'all';      % 'all' : MPC announcements and press conferences, as in the paper; 'decisions'
opt.drop_dates    = {};         % dates left out of every run, e.g. {'2008-11-06'}
opt.bands  = 'bootstrap'; opt.levels = [68 90]; opt.bootstrap_draws = 300;
opt.first_year = dc.first_year; opt.last_year = dc.last_year; opt.lags = 12; opt.horizon = 36;
opt.make_figure = false; opt.show_figure = false; opt.save_table = false;

if run_var
    G = uk_ecb_order(struct('date_events', opt.events, 'make_figure', false, 'show_figure', false, 'save_table', false));
    %       label                      ecb_days  only_dates
    grp = {'days shared with the ECB', 'only',   {};
           'baseline events',          'keep',   G.no_ecb_earlier_dates;
           'all events',               'keep',   {}};
    fac = {'database', 'daily'}; lab = {'window factor', 'daily factor'};
    R = cell(size(grp, 1), 2); O = R; L = {};
    for i = 1:size(grp, 1)
        for j = 1:2
            fprintf('\n========== %s, %s ==========\n', grp{i, 1}, lab{j});
            a = opt; a.ecb_days = grp{i, 2}; a.only_dates = grp{i, 3}; a.factors = fac{j}; [R{i, j}, O{i, j}] = uk_braun_var(a);
            ir = R{i, j}.irf; lo = R{i, j}.lo(:, :, 1); hi = R{i, j}.hi(:, :, 1);
            L{end + 1} = sprintf('%-26s %-14s %6d %6.1f | %+7.3f %+7.3f [%+.2f,%+.2f] %+7.3f [%+.2f,%+.2f] | %+6.2f [%+.2f,%+.2f] | %+7.3f [%+.2f,%+.2f] | %+6.2f [%+.2f,%+.2f] | %+7.3f %+7.3f | %d (%.0f%%)', grp{i, 1}, lab{j}, ...
                numel(O{i, j}.events_used), O{i, j}.F(1), ir(7, 6), ir(13, 6), lo(13, 6), hi(13, 6), ir(25, 6), lo(25, 6), hi(25, 6), ir(3, 7), lo(3, 7), hi(3, 7), ir(13, 5), lo(13, 5), hi(13, 5), ...
                ir(1, 4), lo(1, 4), hi(1, 4), ir(1, 1), ir(1, 2), O{i, j}.largest_month, 100 * O{i, j}.largest_share); %#ok<SAGROW>
        end
    end
    fprintf('\nResponses to a %s shock of one standard deviation (%d%% bands in brackets)\n', opt.instrument, opt.levels(1));
    fprintf('%-26s %-14s %6s %6s | %7s %-21s %-21s | %-20s | %-22s | %-20s | %7s %7s | %s\n', 'events', 'instrument', 'number', 'F', 'CPI 6m', 'CPI 12 months', 'CPI 24 months', 'ERI 2 months', 'GDP 12 months', 'FTSE 0 months', 'Bank R.', '1y gilt', 'largest month (share of the first stage)');
    fprintf('%s\n', L{:});
    uk_braun_compare(R{1, 2}, R{1, 1}, {'factor from the whole day', 'factor from the 30-minute window'}, ...
        struct('name', 'uk_braun_daily_shared', 'show_figure', true, 'second_bands', true, 'title', sprintf('Days shared with the ECB: the %s factor from daily changes and from the window', opt.instrument)));
    uk_braun_compare(R{1, 2}, R{2, 2}, {sprintf('days shared with the ECB (%d events)', numel(O{1, 2}.events_used)), sprintf('baseline (%d events)', numel(O{2, 2}.events_used))}, ...
        struct('name', 'uk_braun_daily_shared_baseline', 'show_figure', true, 'second_bands', true, 'title', sprintf('The %s factor from daily changes: days shared with the ECB and the baseline', opt.instrument)));
end
