% ECB_ORDER  Why are the Bank of England surprises larger on the days shared with
% the ECB, and does it explain the different responses to the target shock?
% Choose the settings below, then press Run (F5).
%
% Part 1 tests the order of the two decisions. On a shared day the MPC announces
% first (12:00 against 12:45 London); on most other days of 1999-2014 the ECB had
% decided a week earlier. It prints, and draws,
%   1. the mean absolute surprise by the time since the last ECB decision, for
%      the meetings at which Bank Rate changed and for the others
%   2. the shared days on which both banks changed rates the same way
%   3. the response of the UK 1-year gilt yield to the ECB surprise on ECB days
%      without an MPC announcement and on shared days
%   4. the Inflation Report months
%   5. the mirror image: the size of the ECB surprises by the same order
%   6. how stock prices read the surprise in the window, by the order
% Part 2 estimates the target shock of Braun, Miranda-Agrippino and Saha (2025)
% from groups of MPC announcements defined by that order, and within each by
% the poor man's sign restriction (policy-type and information-type), prints the responses
% side by side and draws the other days with a recent ECB decision against the
% other days without one.
%
% Writes results/figures/uk_ecb_order.png, results/output/uk_ecb_order.csv and
% results/figures/uk_braun_target_ecb_order.png, uk_braun_target_mpc_first.png, uk_braun_target_same_week.png, uk_braun_target_month_order.png, uk_braun_target_no_ecb_earlier.png. Part 2 takes about five
% minutes and needs data/licensed/bbg_lc61.csv.
clear opt od
here = fileparts(mfilename('fullpath')); addpath(fullfile(here, 'matlab')); addpath(fullfile(here, 'matlab', 'util'));
mpf_setup();

%% 1. The order of the two decisions
od.first_year  = 1999;          % MPC announcements used (the ECB's first year)
od.last_year   = 2019;
od.period      = [2001 2014];   % years of the second block of each table and of the regressions
od.near        = 10;            % an ECB decision at most this many days before the MPC counts as recent
od.make_figure = true; od.show_figure = true; od.save_table = true;
od.date_events = 'all';         % events in the groups used in part 2: 'all' | 'decisions' (keep equal to opt.events below)
S = uk_ecb_order(od);

%% 2. The target shock by group of announcements
run_var = true;                 % false : part 1 only
opt.instrument = 'target';
opt.events     = 'all';         % 'all' : MPC announcements and press conferences, as in the paper; 'decisions' : announcements only
opt.bands  = 'bootstrap'; opt.levels = [68 90]; opt.bootstrap_draws = 500;
opt.first_year = 1997; opt.last_year = 2019; opt.lags = 12; opt.horizon = 36;
opt.make_figure = false; opt.show_figure = false; opt.save_table = false;
jk_stock = '.FTAS';             % stock index of the policy/information split: '.FTAS' All-Share | '.FTMC' FTSE 250 | '.FTSE' FTSE 100

if run_var
    % jk_split: '' all events of the group; 'policy' those at which the rate surprise and the stock index moved in
    % opposite directions in the window; 'information' those at which they moved the same way (Jarocinski and Karadi 2020)
    %       label                                                 ecb_days  only_dates     drop_dates     jk_split
    V = {'all announcements',                                      'keep',   {},            {},            '';
         'all, without the joint moves',                           'keep',   {},            S.joint_dates, '';
         'shared days',                                            'only',   {},            {},            '';
         'shared, joint moves only',                               'only',   S.joint_dates, {},            '';
         'shared, without the joint moves',                        'only',   {},            S.joint_dates, '';
         'other days',                                             'drop',   {},            {},            '';
         sprintf('other, ECB 1-%d days before', od.near),          'drop',   S.near_dates,  {},            '';
         'other, no recent ECB decision',                          'drop',   S.far_dates,   {},            '';
         'the MPC first: shared or no recent ECB',                 'keep',   {},            S.near_dates,  '';
         'no ECB decision the same week',                          'keep',   S.other_week_dates, {},       '';
         'ECB decision the same week',                             'keep',   S.same_week_dates,  {},       '';
         'in the month: the MPC before the ECB',                   'keep',   S.mpc_first_month_dates, {},  '';
         'in the month: the ECB earlier',                          'keep',   S.ecb_first_month_dates, {},  '';
         'in the month: no ECB decision',                          'keep',   S.no_ecb_month_dates,    {},  '';
         'no ECB decision earlier in the month',                   'keep',   S.no_ecb_earlier_dates,  {},  '';
         'ECB earlier in the month or same day',                   'keep',   S.ecb_earlier_or_same_dates, {}, '';
         'shared, policy-type',                                    'only',   {},            {},            'policy';
         'shared, information-type',                               'only',   {},            {},            'information';
         sprintf('ECB 1-%d days before, policy-type', od.near),    'drop',   S.near_dates,  {},            'policy';
         sprintf('ECB 1-%d days before, information', od.near),    'drop',   S.near_dates,  {},            'information';
         'no recent ECB, policy-type',                             'drop',   S.far_dates,   {},            'policy';
         'no recent ECB, information-type',                        'drop',   S.far_dates,   {},            'information'};
    R = cell(size(V, 1), 1); O = R;
    for i = 1:size(V, 1)
        fprintf('\n========== %s ==========\n', V{i, 1});
        a = opt; a.ecb_days = V{i, 2}; a.only_dates = V{i, 3}; a.drop_dates = V{i, 4}; a.jk_split = V{i, 5}; a.jk_stock = jk_stock; [R{i}, O{i}] = uk_braun_var(a);
    end
    fprintf('\nTarget shock of one standard deviation: responses by group of MPC announcements (%d-%d)\n', opt.first_year, opt.last_year);
    fprintf('%-34s %6s %6s | %-23s | %-23s | %8s %8s %8s\n', '', '', '', 'consumer prices (%)', 'sterling index (%)', 'GDP (%)', 'FTSE (%)', '1y gilt');
    fprintf('%-34s %6s %6s | %7s %7s %7s | %7s %7s %7s | %8s %8s %8s\n', 'announcements', 'events', 'F', '6m', '12m', '24m', '0m', '2m', '12m', '0m', '0m', '0m');
    for i = 1:size(V, 1)
        ir = R{i}.irf;
        fprintf('%-34s %6d %6.1f | %+7.3f %+7.3f %+7.3f | %+7.2f %+7.2f %+7.2f | %+8.3f %+8.2f %+8.3f   largest month %d (%.0f%% of the first stage)\n', V{i, 1}, numel(O{i}.events_used), O{i}.F(1), ...
                ir(7, 6), ir(13, 6), ir(25, 6), ir(1, 7), ir(3, 7), ir(13, 7), ir(1, 5), ir(1, 4), ir(1, 2), O{i}.largest_month, 100 * O{i}.largest_share);
    end
    uk_braun_compare(R{15}, R{16}, {sprintf('no ECB decision earlier in the month (%d events)', numel(O{15}.events_used)), sprintf('ECB earlier or the same day (%d events)', numel(O{16}.events_used))}, ...
        struct('name', 'uk_braun_target_no_ecb_earlier', 'show_figure', true, 'second_bands', true, 'title', 'Target shock: MPC announcements with no ECB decision earlier in the month, and the others'));
    uk_braun_compare(R{12}, R{13}, {sprintf('the MPC before the ECB (%d events)', numel(O{12}.events_used)), sprintf('the ECB earlier in the month (%d events)', numel(O{13}.events_used))}, ...
        struct('name', 'uk_braun_target_month_order', 'show_figure', true, 'second_bands', true, 'title', 'Target shock by the order of the MPC and the ECB within the month'));
    uk_braun_compare(R{10}, R{11}, {sprintf('no ECB decision the same week (%d events)', numel(O{10}.events_used)), sprintf('ECB decision the same week (%d events)', numel(O{11}.events_used))}, ...
        struct('name', 'uk_braun_target_same_week', 'show_figure', true, 'second_bands', true, 'title', 'Target shock: MPC announcements with and without an ECB decision in the same week'));
    uk_braun_compare(R{9}, R{7}, {sprintf('the MPC first (%d events)', numel(O{9}.events_used)), sprintf('ECB 1-%d days before (%d events)', od.near, numel(O{7}.events_used))}, ...
        struct('name', 'uk_braun_target_mpc_first', 'show_figure', true, 'second_bands', true, 'title', 'Target shock: the MPC first (shared day or no recent ECB decision), and after the ECB'));
    uk_braun_compare(R{8}, R{7}, {sprintf('no recent ECB decision (%d events)', numel(O{8}.events_used)), sprintf('ECB 1-%d days before (%d events)', od.near, numel(O{7}.events_used))}, ...
        struct('name', 'uk_braun_target_ecb_order', 'show_figure', true, 'second_bands', true, ...
               'title', 'Target shock, MPC announcements not shared with the ECB, by the last ECB decision'));
end
