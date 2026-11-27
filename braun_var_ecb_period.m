% BRAUN_VAR_ECB_PERIOD  Why does leaving out the days shared with the ECB remove the
% price puzzle? The shared days and the years 2001-2008. Choose the settings
% below, then press Run (F5).
%
% The run first prints where the variation of the target factor lies: the share
% of the squared surprises by period, for the events on the day of an ECB
% decision and for the others, and the largest events of each group. It then
% estimates the target shock of Braun, Miranda-Agrippino and Saha (2025) from
% all events, from the shared days, and with the events of the chosen years left
% out or kept alone, and prints the responses side by side. Last, it splits the
% responses of the shared days and of the baseline events into the contribution
% of each month.
% It takes about three minutes and needs data/licensed/bbg_lc61.csv.
clear opt
here = fileparts(mfilename('fullpath')); addpath(fullfile(here, 'matlab')); addpath(fullfile(here, 'matlab', 'util'));
P = mpf_setup();

years   = [2001 2008];          % the years set apart
periods = {[1997 2000], [2001 2008], [2009 2014], [2015 2019]};   % periods of the decomposition
opt.instrument = 'target';
opt.events     = 'all';         % 'all' : MPC announcements and press conferences, as in the paper; 'decisions'
opt.bands  = 'bootstrap'; opt.levels = [68 90]; opt.bootstrap_draws = 300;
opt.first_year = 1997; opt.last_year = 2019; opt.lags = 12; opt.horizon = 36;
opt.make_figure = false; opt.show_figure = false; opt.save_table = false;

%% Where the variation of the target factor lies
E = uk_mpd(P); dd = E.dd(:); dv = datevec(dd); y = dv(:, 1); t = 100 * E.T(:);
A = read_mpd_sheet(fullfile(P.raw, 'dl_ea', 'EA-MPD.xlsx'), 'Monetary Event Window', 'date'); sh = ismember(dd, A.dn(:));
g = y >= opt.first_year & y <= opt.last_year & isfinite(t); if strcmp(opt.events, 'decisions'), g = g & E.isMPC(:); end
tot = sum(t(g) .^ 2); lab = {'on the day of an ECB decision', 'on other days'};
fprintf('\nSquared target surprises of the %d events of %d-%d: share by period\n%-32s %-10s %7s %14s %14s\n', sum(g), opt.first_year, opt.last_year, 'events', 'years', 'events', 'of the total', 'of the group');
for s = [1 0]
    gs = g & sh == s;
    for p = 1:numel(periods)
        k = gs & y >= periods{p}(1) & y <= periods{p}(2);
        fprintf('%-32s %d-%d %7d %13.1f%% %13.1f%%\n', lab{2 - s}, periods{p}, sum(k), 100 * sum(t(k) .^ 2) / tot, 100 * sum(t(k) .^ 2) / sum(t(gs) .^ 2));
    end
end
for s = [1 0]
    k = find(g & sh == s); [~, o] = sort(abs(t(k)), 'descend'); k = k(o(1:min(8, end)));
    fprintf('largest %s: %s\n', lab{2 - s}, strjoin(arrayfun(@(i) sprintf('%s %+.1f bp', datestr(dd(i), 'dd mmm yyyy'), t(i)), k', 'UniformOutput', false), '; '));
end

%% The target shock with and without the events of those years
yt = sprintf('%d-%d', years(1), years(end));
%     label                                        ecb_days  event_years  exclude_years        add_oil
V = {'all events',                                 'keep',   [],          [],                  false;
     ['all events, without those of ' yt],         'keep',   [],          years(1):years(end), false;
     ['events of ' yt ' only'],                    'keep',   years,       [],                  false;
     ['events of ' yt ' only, with the oil price'], 'keep',  years,       [],                  true;
     'shared days',                                'only',   [],          [],                  false;
     ['shared days of ' yt],                       'only',   years,       [],                  false;
     ['shared days, without ' yt],                 'only',   [],          years(1):years(end), false;
     'other days',                                 'drop',   [],          [],                  false;
     ['other days of ' yt],                        'drop',   years,       [],                  false};
L = cell(size(V, 1), 1);
for i = 1:size(V, 1)
    fprintf('\n========== %s ==========\n', V{i, 1});
    a = opt; a.ecb_days = V{i, 2}; a.event_years = V{i, 3}; a.exclude_years = V{i, 4}; a.add_oil = V{i, 5}; [R, O] = uk_braun_var(a);
    ir = R.irf; lo = R.lo(:, :, 1); hi = R.hi(:, :, 1);
    L{i} = sprintf('%-42s %6d %6.1f | %+7.3f %+7.3f [%+.2f,%+.2f] %+7.3f [%+.2f,%+.2f] | %+7.2f [%+.2f,%+.2f] | %+7.3f | %+7.2f [%+.2f,%+.2f] | %d (%.0f%%)', V{i, 1}, numel(O.events_used), O.F(1), ...
        ir(7, 6), ir(13, 6), lo(13, 6), hi(13, 6), ir(25, 6), lo(25, 6), hi(25, 6), ir(3, 7), lo(3, 7), hi(3, 7), ir(13, 5), ir(1, 4), lo(1, 4), hi(1, 4), O.largest_month, 100 * O.largest_share);
end
fprintf('\nTarget shock of one standard deviation (%d%% bands in brackets)\n', opt.levels(1));
fprintf('%-42s %6s %6s | %7s %-21s %-21s | %-22s | %7s | %-22s | %s\n', 'events', 'number', 'F', 'CPI 6m', 'CPI 12 months', 'CPI 24 months', 'sterling 2 months', 'GDP 12m', 'FTSE 0 months', 'largest month (share of the first stage)');
fprintf('%s\n', L{:});

%% Which months carry the responses: the shared days and the baseline events
% An exact decomposition of each response into the contribution of every month (uk_braun_months). The baseline events
% are those with no ECB decision earlier in the month and none the same day.
G = uk_ecb_order(struct('date_events', opt.events, 'make_figure', false, 'show_figure', false, 'save_table', false));
a = opt; a.ecb_days = 'only'; [Rs, Os] = uk_braun_var(a);
b = opt; b.only_dates = G.no_ecb_earlier_dates; [Rb, Ob] = uk_braun_var(b);
Ts = uk_braun_months(Rs, Os, struct('label', 'events on the day of an ECB decision'));
Tb = uk_braun_months(Rb, Ob, struct('label', 'baseline events, no ECB decision earlier in the month'));
