% ECB_LEVEL_TIMING  The days shared with the ECB: does the level of the Bank of
% England surprise hold until the close? Choose the settings below, then press
% Run (F5).
%
% The window surprise of the short-sterling futures is split into its level (the
% fourth future, the rate expected a year ahead) and its timing (the front future
% net of the fourth). On the shared days the MPC speaks at 12:00 London and the
% ECB at 12:45, so the window closes before the ECB is heard.
%
% Part 1 compares three groups of events, the days shared with the ECB, the
% events with an ECB decision earlier in the month and the baseline (neither):
%   A. the size of the two parts
%   B. how much of each part is in the gilt yield at the close and five days later
%   C. the rest of the day against the level part of the window
%   D. on shared days, the rest of the day on the ECB surprise
%   E. check B by sub-period
%   F. stock prices and sterling in the window on the two parts
% Part 1b does check B for every window surprise of the UK-MPD with a daily
% counterpart (futures, gilts of 1 to 10 years, stock indices, sterling): the
% change over the day on the change of the same series in the window.
% Part 2 uses, on the MPC announcements of the shared days and of the baseline,
% three instruments in the proxy VAR of Braun, Miranda-Agrippino and Saha (2025):
% the level part of the window, the timing part of the window, and the change of
% the 2-year gilt yield over the whole day. The last one is not a clean Bank of
% England surprise (it holds the ECB and the other news of the day) and it is a
% weak instrument for Bank Rate: read it as a check, not as an estimate.
%
% Part 3 splits the announcements of each group by what happened after the
% window: the level part held (the 2-year gilt closed the day on the same side
% and by at least half of it) or was taken back, and estimates the target shock
% from each half. The split conditions on the rest of the day, which holds other
% news too: it is a consistency check, not an identification.
%
% Writes results/figures/uk_ecb_level_timing.png, uk_ecb_taken_back.png and
% uk_braun_level_window_day.png, and results/output/uk_ecb_level_timing.csv and
% uk_ecb_taken_back.csv. Part 3 writes results/figures/uk_braun_target_held_taken_back.png. Parts 2 and 3 take about
% three minutes each and need data/licensed/bbg_lc61.csv.
clear opt lt tb sp
here = fileparts(mfilename('fullpath')); addpath(fullfile(here, 'matlab')); addpath(fullfile(here, 'matlab', 'util'));
mpf_setup();

%% 1. The two parts on shared days and on the other days
lt.first_year   = 1997;
lt.last_year    = 2019;
lt.exclude      = {'2008-11-06'};                                   % dates left out of the shared days; {} = none
lt.ecb_surprise = {'event:OIS_1Y', 'event:DE2Y', 'release:OIS_3M'}; % EA-MPD measures of the ECB surprise, 'window:column'
lt.periods      = [1997 2000; 2001 2008; 2009 2019];                % sub-periods of check E
lt.min_level    = 2;                                                % smallest level surprise (bp) in the sign check
lt.make_figure = true; lt.show_figure = true; lt.save_table = true;
S = uk_ecb_level_timing(lt);

%% 1b. Every window surprise: how much of it is in the price at the close?
tb.first_year  = lt.first_year;
tb.last_year   = lt.last_year;
tb.exclude     = lt.exclude;
tb.horizons    = [0 1 5];       % trading days after the announcement; 0 = the close of the day
tb.make_figure = true; tb.show_figure = true; tb.save_table = true;
T = uk_ecb_taken_back(tb);

%% 2. The proxy VAR with the window and with the whole day
run_var = true;                 % false : part 1 only
opt.bands  = 'bootstrap'; opt.levels = [68 90]; opt.bootstrap_draws = 300;
opt.first_year = lt.first_year; opt.last_year = lt.last_year; opt.lags = 12; opt.horizon = 36; opt.sign_variable = 'bank_rate';
opt.make_figure = false; opt.show_figure = false; opt.save_table = false;

if run_var
    ds = S.day_events.shared; db = S.day_events.baseline;   % columns: date, 2-year gilt over the day, level part, timing part
    %     label                                              events [datenum, value]
    V = {'shared days: level part of the window',            ds(:, [1 3]);
         'shared days: timing part of the window',           ds(:, [1 4]);
         'shared days: 2-year gilt over the day',            ds(:, [1 2]);
         'baseline: level part of the window',               db(:, [1 3]);
         'baseline: timing part of the window',              db(:, [1 4]);
         'baseline: 2-year gilt over the day',               db(:, [1 2])};
    R = cell(size(V, 1), 1); O = R;
    for i = 1:size(V, 1)
        fprintf('\n========== %s ==========\n', V{i, 1});
        a = opt; a.custom_events = V{i, 2}; [R{i}, O{i}] = uk_braun_var(a);
    end
    fprintf('\nResponses to a shock of one standard deviation, MPC announcements (%d%% bands in brackets; F is the first stage on Bank Rate)\n', opt.levels(1));
    fprintf('%-40s %6s %6s | %7s %-21s %-21s | %-22s | %7s | %-22s | %8s | %s\n', 'instrument', 'events', 'F', 'CPI 6m', 'CPI 12 months', 'CPI 24 months', 'sterling 2 months', 'GDP 12m', 'FTSE 0 months', '1y gilt', 'largest month (share of the first stage)');
    for i = 1:size(V, 1)
        ir = R{i}.irf; lo = R{i}.lo(:, :, 1); hi = R{i}.hi(:, :, 1);
        fprintf('%-40s %6d %6.1f | %+7.3f %+7.3f [%+.2f,%+.2f] %+7.3f [%+.2f,%+.2f] | %+7.2f [%+.2f,%+.2f] | %+7.3f | %+7.2f [%+.2f,%+.2f] | %+8.3f | %d (%.0f%%)\n', V{i, 1}, size(V{i, 2}, 1), O{i}.F(1), ...
                ir(7, 6), ir(13, 6), lo(13, 6), hi(13, 6), ir(25, 6), lo(25, 6), hi(25, 6), ir(3, 7), lo(3, 7), hi(3, 7), ir(13, 5), ir(1, 4), lo(1, 4), hi(1, 4), ir(1, 2), O{i}.largest_month, 100 * O{i}.largest_share);
    end
    uk_braun_compare(R{1}, R{3}, {'level part of the window', 'change of the 2-year gilt yield over the day'}, ...
        struct('name', 'uk_braun_level_window_day', 'show_figure', true, 'second_bands', true, 'title', 'Days shared with the ECB: the level of the surprise in the window and over the whole day'));
end

%% 3. The target shock from the surprises that held and from those taken back
run_split = true;               % false : skip
sp.min_level = 1;               % level surprises below this many bp are left out of both halves
sp.held      = 0.5;             % held: the 2-year gilt closes on the same side by at least this share of the level part
sp.exclude   = {};              % dates left out, e.g. {'2008-11-06'}

if run_split
    b = opt; b.instrument = 'target'; b.events = 'decisions';
    xd = []; if ~isempty(sp.exclude), xd = cellfun(@(s) datenum(s, 'yyyy-mm-dd'), sp.exclude); end
    V = {}; gn = {'shared days', 'shared'; 'baseline', 'baseline'};
    for q = 1:2
        d = S.day_events.(gn{q, 2}); d = d(~ismember(d(:, 1), xd), :); big = abs(d(:, 3)) >= sp.min_level;
        held = sign(d(:, 2)) == sign(d(:, 3)) & abs(d(:, 2)) >= sp.held * abs(d(:, 3)); ss = sum(d(:, 3) .^ 2);
        fprintf('%s: %d announcements with a level surprise of %g bp or more; held %d (%.0f%% of the squared level surprise), taken back %d (%.0f%%)\n', gn{q, 1}, sum(big), sp.min_level, ...
            sum(big & held), 100 * sum(d(big & held, 3) .^ 2) / ss, sum(big & ~held), 100 * sum(d(big & ~held, 3) .^ 2) / ss);
        V = [V; {[gn{q, 1} ': level held to the close'], d(big & held, 1); [gn{q, 1} ': level taken back'], d(big & ~held, 1)}]; %#ok<AGROW>
    end
    Rs = cell(size(V, 1), 1); Os = Rs;
    for i = 1:size(V, 1)
        fprintf('\n========== %s ==========\n', V{i, 1});
        a = b; a.only_dates = V{i, 2}; [Rs{i}, Os{i}] = uk_braun_var(a);
    end
    fprintf('\nTarget shock of one standard deviation, MPC announcements (%d%% bands in brackets)\n', opt.levels(1));
    fprintf('%-40s %6s %6s | %7s %-21s %-21s | %-22s | %-22s | %-22s | %8s | %s\n', 'announcements', 'events', 'F', 'CPI 6m', 'CPI 12 months', 'CPI 24 months', 'sterling 2 months', 'GDP 12 months', 'FTSE 0 months', '1y gilt', 'largest month (share of the first stage)');
    for i = 1:size(V, 1)
        ir = Rs{i}.irf; lo = Rs{i}.lo(:, :, 1); hi = Rs{i}.hi(:, :, 1);
        fprintf('%-40s %6d %6.1f | %+7.3f %+7.3f [%+.2f,%+.2f] %+7.3f [%+.2f,%+.2f] | %+7.2f [%+.2f,%+.2f] | %+7.3f [%+.2f,%+.2f] | %+7.2f [%+.2f,%+.2f] | %+8.3f | %d (%.0f%%)\n', V{i, 1}, numel(Os{i}.events_used), Os{i}.F(1), ...
                ir(7, 6), ir(13, 6), lo(13, 6), hi(13, 6), ir(25, 6), lo(25, 6), hi(25, 6), ir(3, 7), lo(3, 7), hi(3, 7), ir(13, 5), lo(13, 5), hi(13, 5), ir(1, 4), lo(1, 4), hi(1, 4), ir(1, 2), Os{i}.largest_month, 100 * Os{i}.largest_share);
    end
    uk_braun_compare(Rs{2}, Rs{3}, {sprintf('shared days, level taken back (%d events)', numel(Os{2}.events_used)), sprintf('baseline, level held to the close (%d events)', numel(Os{3}.events_used))}, ...
        struct('name', 'uk_braun_target_held_taken_back', 'show_figure', true, 'second_bands', true, 'title', 'Target shock: surprises taken back by the close on shared days, and surprises that held in the baseline'));
end
