% FED_ORDER  Is the transmission of UK monetary policy standard when the Bank of
% England moves after the Fed and the ECB? Choose the settings below, then press
% Run (F5).
%
% Part 1, the order of the MPC, ECB and Fed decisions (the FOMC statement comes
% after the London close, so "the day before" is about 17 hours before the MPC):
%   1. the mean absolute BoE surprise by the last FOMC statement, for the
%      meetings at which Bank Rate changed and for the others
%   2. the two-way split, ECB order by Fed order: size of the surprise and how
%      stock prices read it in the window
%   3. the response of the UK 1-year gilt yield to the Fed surprise
% Part 2 estimates the target shock of Braun, Miranda-Agrippino and Saha (2025)
% from groups of MPC announcements: after both banks, after one of them, after
% neither, and on the days shared with the ECB; it prints the responses side by
% side and draws the announcements after both banks against those after neither.
%
% Writes results/figures/uk_fed_order.png, results/output/uk_fed_order.csv and
% results/figures/uk_braun_target_fed_order.png. Part 2 takes about four minutes
% and needs data/licensed/bbg_lc61.csv.
clear opt fo
here = fileparts(mfilename('fullpath')); addpath(fullfile(here, 'matlab')); addpath(fullfile(here, 'matlab', 'util'));
mpf_setup();

%% 1. The order of the decisions
fo.first_year  = 1997;
fo.last_year   = 2019;
fo.near        = 10;            % a decision of the other bank at most this many days before the MPC counts as recent
fo.fed_rate    = 'ED4';         % US-MPD column of the Fed surprise in check 3: 'ED4' (fourth eurodollar future), 'FF4', 'MP1'
fo.make_figure = true; fo.show_figure = true; fo.save_table = true;
S = uk_fed_order(fo);

%% 2. The target shock by who had spoken before the MPC
run_var = true;                 % false : part 1 only
opt.instrument = 'target'; opt.events = 'decisions';
opt.bands  = 'bootstrap'; opt.levels = [68 90]; opt.bootstrap_draws = 300;
opt.first_year = 1997; opt.last_year = 2019; opt.lags = 12; opt.horizon = 36;
opt.make_figure = false; opt.show_figure = false; opt.save_table = false;

if run_var
    d = S.dates;
    %     label                                         only_dates           event_years
    V = {'after the Fed (any ECB order)',               d.after_fed,         [];
         'no Fed in the days before',                   d.no_fed,            [];
         'after both the ECB and the Fed',              d.after_both,        [];
         'after the ECB only',                          d.after_ecb_only,    [];
         'after the Fed only (no recent ECB)',          d.after_fed_only,    [];
         'after neither (the MPC first)',               d.after_neither,     [];
         'shared with the ECB, after the Fed',          d.shared_after_fed,  [];
         'shared with the ECB, no Fed',                 d.shared_no_fed,     [];
         'after at least one, not shared',              d.after_any,         [];
         '1999-2014, after the Fed',                    d.after_fed,         [1999 2014];
         '1999-2014, no Fed',                           d.no_fed,            [1999 2014];
         '2015-2019, after the Fed',                    d.after_fed,         [2015 2019];
         '2015-2019, no Fed',                           d.no_fed,            [2015 2019]};
    R = cell(size(V, 1), 1); O = R;
    for i = 1:size(V, 1)
        fprintf('\n========== %s ==========\n', V{i, 1});
        a = opt; a.only_dates = V{i, 2}; a.event_years = V{i, 3}; [R{i}, O{i}] = uk_braun_var(a);
    end
    fprintf('\nTarget shock of one standard deviation by who had spoken before the MPC (%d%% bands in brackets)\n', opt.levels(1));
    fprintf('%-36s %6s %6s | %-51s | %-22s | %7s | %-22s | %s\n', '', '', '', 'consumer prices (%)', 'sterling index (%)', 'GDP (%)', 'FTSE (%)', 'largest month');
    fprintf('%-36s %6s %6s | %7s %-21s %-21s | %-22s | %7s | %-22s | %s\n', 'announcements', 'events', 'F', '6m', '12 months', '24 months', '2 months', '0m', '0 months', '(share of the first stage)');
    for i = 1:size(V, 1)
        ir = R{i}.irf; lo = R{i}.lo(:, :, 1); hi = R{i}.hi(:, :, 1);
        fprintf('%-36s %6d %6.1f | %+7.3f %+7.3f [%+.2f,%+.2f] %+7.3f [%+.2f,%+.2f] | %+7.2f [%+.2f,%+.2f] | %+7.3f | %+7.2f [%+.2f,%+.2f] | %d (%.0f%%)\n', V{i, 1}, numel(O{i}.events_used), O{i}.F(1), ...
                ir(7, 6), ir(13, 6), lo(13, 6), hi(13, 6), ir(25, 6), lo(25, 6), hi(25, 6), ir(3, 7), lo(3, 7), hi(3, 7), ir(1, 5), ir(1, 4), lo(1, 4), hi(1, 4), O{i}.largest_month, 100 * O{i}.largest_share);
    end
    uk_braun_compare(R{3}, R{6}, {sprintf('after both the ECB and the Fed (%d events)', numel(O{3}.events_used)), sprintf('after neither (%d events)', numel(O{6}.events_used))}, ...
        struct('name', 'uk_braun_target_fed_order', 'show_figure', true, 'second_bands', true, 'title', 'Target shock: MPC announcements after both the ECB and the Fed, and after neither'));
end
