% BRAUN_VAR_TIMING  Two parts of the Bank of England surprise: the level of the
% expected rate and the timing of the change. Choose the settings below, then
% press Run (F5).
%
% The window surprise of the short-sterling futures is split into
%   level    the fourth future, the rate expected about a year ahead
%   timing   the front future net of the fourth: a surprise about when the rate
%            changes that leaves the year-ahead rate where it was
% and each is used as the instrument in the proxy VAR of Braun, Miranda-Agrippino
% and Saha (2025), next to their target factor, for three groups of events: the
% days shared with the ECB, the baseline events (no ECB decision earlier in the
% month and none the same day), and all events. The run prints the responses
% side by side and draws, for the shared days, the timing part against the level
% part, and the same for all events. Writes results/figures/uk_braun_timing_level_shared.png
% and uk_braun_timing_level_all.png. It takes about
% four minutes and needs data/licensed/bbg_lc61.csv.
clear opt
here = fileparts(mfilename('fullpath')); addpath(fullfile(here, 'matlab')); addpath(fullfile(here, 'matlab', 'util'));
mpf_setup();

opt.events        = 'all';      % 'all' : MPC announcements and press conferences, as in the paper; 'decisions'
opt.exclude_years = [];         % years whose events are left out, e.g. 2008:2009; [] = none
opt.zero_months   = {};         % months with the instrument set to zero, e.g. {'200811'}
opt.bands  = 'bootstrap'; opt.levels = [68 90]; opt.bootstrap_draws = 300;
opt.first_year = 1997; opt.last_year = 2019; opt.lags = 12; opt.horizon = 36;
opt.make_figure = false; opt.show_figure = false; opt.save_table = false;

G = uk_ecb_order(struct('date_events', opt.events, 'make_figure', false, 'show_figure', false, 'save_table', false));
%       label                      ecb_days  only_dates
grp = {'days shared with the ECB', 'only',   {};
       'baseline events',          'keep',   G.no_ecb_earlier_dates;
       'all events',               'keep',   {}};
ins = {'target', 'level', 'timing'};
R = cell(size(grp, 1), numel(ins)); O = R; L = {};
for i = 1:size(grp, 1)
    for j = 1:numel(ins)
        fprintf('\n========== %s, %s ==========\n', grp{i, 1}, ins{j});
        a = opt; a.ecb_days = grp{i, 2}; a.only_dates = grp{i, 3}; a.instrument = ins{j}; a.sign_variable = 'bank_rate'; [R{i, j}, O{i, j}] = uk_braun_var(a);
        ir = R{i, j}.irf; lo = R{i, j}.lo(:, :, 1); hi = R{i, j}.hi(:, :, 1);
        L{end + 1} = sprintf('%-26s %-8s %6d %6.1f | %+7.3f %+7.3f [%+.2f,%+.2f] %+7.3f [%+.2f,%+.2f] | %+7.2f [%+.2f,%+.2f] | %+7.3f | %+7.2f [%+.2f,%+.2f] | %+8.3f | %d (%.0f%%)', grp{i, 1}, ins{j}, ...
            numel(O{i, j}.events_used), O{i, j}.F(1), ir(7, 6), ir(13, 6), lo(13, 6), hi(13, 6), ir(25, 6), lo(25, 6), hi(25, 6), ir(3, 7), lo(3, 7), hi(3, 7), ir(13, 5), ir(1, 4), lo(1, 4), hi(1, 4), ir(1, 2), ...
            O{i, j}.largest_month, 100 * O{i, j}.largest_share); %#ok<SAGROW>
    end
end
fprintf('\nResponses to a shock of one standard deviation (%d%% bands in brackets)\n', opt.levels(1));
fprintf('%-26s %-8s %6s %6s | %7s %-21s %-21s | %-22s | %7s | %-22s | %8s | %s\n', 'events', 'part', 'number', 'F', 'CPI 6m', 'CPI 12 months', 'CPI 24 months', 'sterling 2 months', 'GDP 12m', 'FTSE 0 months', '1y gilt', 'largest month (share of the first stage)');
fprintf('%s\n', L{:});
uk_braun_compare(R{1, 3}, R{1, 2}, {'timing: the front future net of the fourth', 'level: the fourth future'}, ...
    struct('name', 'uk_braun_timing_level_shared', 'show_figure', true, 'second_bands', true, 'title', 'Days shared with the ECB: the timing and the level of the Bank of England surprise'));
uk_braun_compare(R{3, 2}, R{3, 3}, {'level: the fourth future', 'timing: the front future net of the fourth'}, ...
    struct('name', 'uk_braun_timing_level_all', 'show_figure', true, 'second_bands', true, 'title', 'All events: the level and the timing of the Bank of England surprise'));
