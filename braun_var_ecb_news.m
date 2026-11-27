% BRAUN_VAR_ECB_NEWS  A wider surprise for the United Kingdom: the Bank of England
% surprises plus the news about UK policy that the ECB decision days carry.
% Choose the settings below, then press Run (F5).
%
% UK rates move with the ECB surprise on the ECB decision days without an MPC
% announcement. UK_ECB_NEWS turns that move into the units of the target factor
% and the run adds it to the monthly instrument of the proxy VAR of Braun,
% Miranda-Agrippino and Saha (2025). It prints the scaling, estimates the target
% shock with the BoE surprises alone, with the ECB-day news added, and with the
% ECB-day news alone, for all MPC announcements and for those that followed an ECB
% decision, and draws the combined surprise against the BoE surprise alone.
%
% Writes results/figures/uk_braun_target_ecb_news.png. It takes about three
% minutes and needs data/licensed/bbg_lc61.csv.
clear opt nw
here = fileparts(mfilename('fullpath')); addpath(fullfile(here, 'matlab')); addpath(fullfile(here, 'matlab', 'util'));
mpf_setup();

%% 1. The news of the ECB days
nw.measure      = 'fitted';     % 'fitted' : the ECB surprise times its pass-through to the UK rate (only the part of the UK
                                %            move explained by the ECB window); 'daily' : the one-day change of the UK rate
nw.ecb_surprise = 'event:DE2Y'; % EA-MPD 'window:column': window 'release' (decision), 'conference' or 'event' (both)
nw.uk_rate      = 'gs1.0';      % Bank of England gilt curve: 'gs1.0' 1-year yield, 'gs0.5' six months
nw.near         = 10;           % days: "followed by an MPC announcement" means within this many days
nw.first_year   = 1999; nw.last_year = 2019;

%% 2. The VAR, as in braun_var.m
opt.instrument = 'target'; opt.events = 'decisions';
opt.zero_months = {};           % months with the instrument set to zero, e.g. {'200811'}
opt.bands  = 'bootstrap'; opt.levels = [68 90]; opt.bootstrap_draws = 300;
opt.first_year = 1997; opt.last_year = 2019; opt.lags = 12; opt.horizon = 36;
opt.make_figure = false; opt.show_figure = false; opt.save_table = false;

%% Run
[Xall, info] = uk_ecb_news(nw);                                   % every ECB day without an MPC announcement
nb = nw; nb.days = 'before_mpc'; Xbef = uk_ecb_news(nb);          % only those followed by an MPC announcement
O = uk_ecb_order(struct('first_year', nw.first_year, 'last_year', nw.last_year, 'near', nw.near, 'make_figure', false, 'show_figure', false, 'save_table', false));
%     label                                               ecb_days  only_dates    extra_events  custom_events
V = {'BoE surprises, all announcements',                  'keep',   {},           [],           [];
     'plus the news of the ECB days',                     'keep',   {},           Xall,         [];
     'news of the ECB days alone',                        'keep',   {},           [],           Xall;
     'BoE surprises after an ECB decision',               'drop',   O.near_dates, [],           [];
     'plus the news of the ECB day before',               'drop',   O.near_dates, Xbef,         []};
R = cell(size(V, 1), 1); Q = R;
for i = 1:size(V, 1)
    fprintf('\n========== %s ==========\n', V{i, 1});
    a = opt; a.ecb_days = V{i, 2}; a.only_dates = V{i, 3}; a.extra_events = V{i, 4}; a.custom_events = V{i, 5}; [R{i}, Q{i}] = uk_braun_var(a);
end
fprintf('\nTarget shock of one standard deviation (%d%% bands in brackets); one bp of ECB surprise counts as %.2f bp of target factor\n', opt.levels(1), info.scale);
fprintf('%-38s %6s | %7s %-21s %-21s | %-22s | %7s %7s | %-22s\n', 'instrument', 'F', 'CPI 6m', 'CPI 12 months', 'CPI 24 months', 'sterling 2 months', 'GDP 0m', 'GDP 12m', 'FTSE 0 months');
for i = 1:size(V, 1)
    ir = R{i}.irf; lo = R{i}.lo(:, :, 1); hi = R{i}.hi(:, :, 1);
    fprintf('%-38s %6.1f | %+7.3f %+7.3f [%+.2f,%+.2f] %+7.3f [%+.2f,%+.2f] | %+7.2f [%+.2f,%+.2f] | %+7.3f %+7.3f | %+7.2f [%+.2f,%+.2f]\n', V{i, 1}, Q{i}.F(1), ...
            ir(7, 6), ir(13, 6), lo(13, 6), hi(13, 6), ir(25, 6), lo(25, 6), hi(25, 6), ir(3, 7), lo(3, 7), hi(3, 7), ir(1, 5), ir(13, 5), ir(1, 4), lo(1, 4), hi(1, 4));
end
uk_braun_compare(R{2}, R{1}, {'BoE surprises plus the news of the ECB days', 'BoE surprises alone'}, ...
    struct('name', 'uk_braun_target_ecb_news', 'show_figure', true, 'second_bands', true, 'title', 'Target shock: the Bank of England surprises with and without the news of the ECB days'));
