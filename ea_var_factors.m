% EA_VAR_FACTORS  Does leaving out the days shared with the Bank of England change
% the transmission of the ECB factors? Choose the settings below, then press
% Run (F5).
%
% The target, timing, forward-guidance and QE factors of the ECB are rebuilt from
% the EA-MPD window surprises as in Altavilla et al. (2019) (ea_factors). Each is
% used as the external instrument in the monthly proxy VAR of the euro area
% (ea_proxy_var), three times: with every ECB decision, with the decisions that
% share the day with an MPC announcement left out, and with those decisions
% only. On a shared day the MPC announces at 12:00 London and the ECB at 12:45.
%
% The run prints the responses side by side and draws, for each factor, the
% decisions without the shared days against the shared days.
%
% Writes results/figures/ea_factor_<factor>_boe_days.png. It takes about six
% minutes and needs data/licensed/ea_daily.csv.
clear opt
here = fileparts(mfilename('fullpath')); addpath(fullfile(here, 'matlab')); addpath(fullfile(here, 'matlab', 'util'));
mpf_setup();

factors = {'target', 'timing', 'fg', 'qe'};      % any subset
opt.zero_months = {};                             % months with the instrument set to zero, e.g. {'200811'}
opt.bands  = 'bootstrap'; opt.levels = [68 90]; opt.bootstrap_draws = 300;
opt.first_year = 2000; opt.last_year = 2019; opt.lags = 12; opt.horizon = 36;
opt.make_figure = false; opt.show_figure = false; opt.save_table = false;

grp = {'all ECB decisions', 'keep'; 'without the days shared with the MPC', 'drop'; 'days shared with the MPC only', 'only'};
R = cell(numel(factors), 3); O = R; L = {};
for i = 1:numel(factors)
    for j = 1:3
        fprintf('\n========== %s factor, %s ==========\n', factors{i}, grp{j, 1});
        a = opt; a.instrument = factors{i}; a.boe_days = grp{j, 2}; [R{i, j}, O{i, j}] = ea_proxy_var(a);
        ir = R{i, j}.irf; lo = R{i, j}.lo(:, :, 1); hi = R{i, j}.hi(:, :, 1);
        L{end + 1} = sprintf('%-8s %-38s %6d %6.1f | %+7.3f %+7.3f [%+.2f,%+.2f] %+7.3f [%+.2f,%+.2f] | %+7.3f [%+.2f,%+.2f] | %+6.2f [%+.2f,%+.2f] | %+6.2f [%+.2f,%+.2f] | %+7.3f %+7.3f', factors{i}, grp{j, 1}, ...
            numel(O{i, j}.events_used), O{i, j}.F(2), ir(7, 6), ir(13, 6), lo(13, 6), hi(13, 6), ir(25, 6), lo(25, 6), hi(25, 6), ir(13, 5), lo(13, 5), hi(13, 5), ir(1, 4), lo(1, 4), hi(1, 4), ir(3, 7), lo(3, 7), hi(3, 7), ir(1, 1), ir(1, 2)); %#ok<SAGROW>
    end
end
fprintf('\nEuro area: responses to a shock of one standard deviation (%d%% bands in brackets). F: first stage on the 1-year Bund yield\n', opt.levels(1));
fprintf('%-8s %-38s %6s %6s | %7s %-21s %-21s | %-22s | %-20s | %-20s | %7s %7s\n', 'factor', 'ECB decisions', 'number', 'F', 'HICP 6m', 'HICP 12 months', 'HICP 24 months', 'GDP 12 months', 'Stoxx 0 months', 'euro 2 months', '3m rate', '1y Bund');
fprintf('%s\n', L{:});
for i = 1:numel(factors)
    uk_braun_compare(R{i, 2}, R{i, 3}, {sprintf('without the shared days (%d decisions)', numel(O{i, 2}.events_used)), sprintf('shared days only (%d decisions)', numel(O{i, 3}.events_used))}, ...
        struct('name', sprintf('ea_factor_%s_boe_days', factors{i}), 'show_figure', true, 'second_bands', true, 'title', sprintf('Euro area, %s factor: ECB decisions without and with an MPC announcement the same day', factors{i})));
end
