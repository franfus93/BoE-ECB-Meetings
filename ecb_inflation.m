% ECB_INFLATION  Does the bank that speaks first reveal news about global
% inflation, and is that the source of the price puzzle? Choose the settings
% below, then press Run (F5).
%
% Part 1, by the order of the MPC and ECB decisions (same day, the MPC first; ECB
% 1 to 10 days before; no recent ECB decision):
%   1. the response of implied inflation (break-evens, forward inflation) to the
%      target factor over one and two days
%   2. the target factor, and the ECB surprise, on the change of the oil price
%      in the weeks before the meeting (needs data/licensed/brent_daily.csv)
%   3. the response of UK implied inflation, real and nominal yields to the ECB
%      surprise on ECB decision days, by who spoke first and by sub-period
%      (second figure, uk_ecb_inflation_after_ecb.png)
% Part 2 estimates the target shock of Braun, Miranda-Agrippino and Saha (2025)
% by group of announcements in four versions of the VAR: as in the paper, with
% the oil price added, with consumer prices without energy, and with both.
%
% Writes results/figures/uk_ecb_inflation.png and results/output/uk_ecb_inflation.csv.
% Part 2 takes about five minutes and needs data/licensed/bbg_lc61.csv.
clear opt io
here = fileparts(mfilename('fullpath')); addpath(fullfile(here, 'matlab')); addpath(fullfile(here, 'matlab', 'util'));
mpf_setup();

%% 1. Implied inflation and oil by the order of the decisions
io.first_year = 1999; io.last_year = 2019;
io.near       = 10;             % an ECB decision at most this many days before the MPC counts as recent
io.exclude    = {'2008-11-06'}; % dates left out of a second row for the shared days; {} = none
io.oil_days   = [20 60];        % trading days over which the oil price change before the meeting is measured
io.ecb_surprises = {'event:DE2Y', 'release:OIS_3M'};   % ECB surprise in check 3: EA-MPD 'window:column'
io.subperiods = {[1999 2002], [2003 2007], [2008 2019]};    % check 3 by sub-period
io.make_figure = true; io.show_figure = true; io.save_table = true;
S = uk_ecb_inflation(io);

%% 2. The target shock with the oil price in the VAR and with prices without energy
run_var = true;                 % false : part 1 only
opt.instrument = 'target'; opt.events = 'decisions';
opt.bands  = 'bootstrap'; opt.levels = [68 90]; opt.bootstrap_draws = 200;
opt.first_year = 1997; opt.last_year = 2019; opt.lags = 12; opt.horizon = 36;
opt.make_figure = false; opt.show_figure = false; opt.save_table = false;

if run_var
    O = uk_ecb_order(struct('first_year', io.first_year, 'last_year', io.last_year, 'near', io.near, 'make_figure', false, 'show_figure', false, 'save_table', false));
    %     label                                            ecb_days  only_dates    jk_split
    G = {'all announcements',                              'keep',   {},           '';
         'shared days',                                    'only',   {},           '';
         'shared, policy-type',                            'only',   {},           'policy';
         sprintf('other, ECB 1-%d days before', io.near),  'drop',   O.near_dates, '';
         'other, no recent ECB decision',                  'drop',   O.far_dates,  ''};
    %     label                              add_oil  cpi_series
    V = {'as in the paper',                  false,   'CPI_ALL';
         'with the oil price',               true,    'CPI_ALL';
         'prices without energy',            false,   'CPI_EX_ENER';
         'oil and prices without energy',    true,    'CPI_EX_ENER'};
    L = cell(size(G, 1) * size(V, 1), 1); n = 0;
    for i = 1:size(G, 1)
        for v = 1:size(V, 1)
            fprintf('\n========== %s, %s ==========\n', G{i, 1}, V{v, 1});
            a = opt; a.ecb_days = G{i, 2}; a.only_dates = G{i, 3}; a.jk_split = G{i, 4}; a.add_oil = V{v, 2}; a.cpi_series = V{v, 3}; [R, out] = uk_braun_var(a);
            ir = R.irf; lo = R.lo(:, :, 1); hi = R.hi(:, :, 1); ot = ''; if V{v, 2}, ot = sprintf('%+8.1f', ir(1, 8)); end
            n = n + 1; L{n} = sprintf('%-30s %-30s %6.1f | %+7.3f [%+.2f,%+.2f] %+7.3f [%+.2f,%+.2f] %+7.3f | %+7.2f | %+7.3f | %+7.2f | %s', G{i, 1}, V{v, 1}, out.F(1), ...
                ir(7, 6), lo(7, 6), hi(7, 6), ir(13, 6), lo(13, 6), hi(13, 6), ir(25, 6), ir(3, 7), ir(1, 5), ir(1, 4), ot);
        end
    end
    fprintf('\nTarget shock of one standard deviation, by group of MPC announcements and version of the VAR (%d%% bands in brackets)\n', opt.levels(1));
    fprintf('%-30s %-30s %6s | %-55s | %7s | %7s | %7s | %s\n', '', '', '', 'consumer prices (%)', 'ERI (%)', 'GDP (%)', 'FTSE(%)', 'oil (%)');
    fprintf('%-30s %-30s %6s | %-21s %-21s %-11s | %7s | %7s | %7s | %s\n', 'announcements', 'VAR', 'F', '6 months', '12 months', '24 months', '2m', '0m', '0m', '0m');
    fprintf('%s\n', L{:});
end
