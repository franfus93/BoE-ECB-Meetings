% BRAUN_VAR_STERLING  The pound in place of the interest-rate surprise: does the
% exchange rate avoid the problem of the days shared with the ECB? Choose the
% settings below, then press Run (F5).
%
% On the days shared with the ECB about half of the window move of UK interest
% rates is gone by the close, and the target shock built from those days does
% not transmit like a tightening. In the same window the pound moves about a
% third as much per basis point of rate surprise, close to the share of the rate
% move that lasts. This script uses the window change of the pound as the
% external instrument in the proxy VAR of Braun, Miranda-Agrippino and Saha
% (2025), next to their target factor, for three groups of events:
%   the days shared with the ECB
%   the baseline (no ECB decision that day or earlier in the month)
%   all events
% With the pound as instrument the shock is normalised so that the sterling
% index rises on impact, and F is the first stage on the sterling index; with
% the target factor it is Bank Rate. The run prints the responses side by side
% and draws, for the shared days, the pound against the target factor, and for
% the pound, the shared days against the baseline.
%
% Read it as a robustness check, not as an identification: a shock that lifts
% sterling lowers import prices whatever its source, and the pound is a weak
% instrument for Bank Rate.
%
% Writes results/figures/uk_braun_sterling_shared.png and
% uk_braun_sterling_shared_baseline.png. It takes about five minutes and needs
% data/licensed/bbg_lc61.csv.
clear opt
here = fileparts(mfilename('fullpath')); addpath(fullfile(here, 'matlab')); addpath(fullfile(here, 'matlab', 'util'));
mpf_setup();

opt.events        = 'all';             % 'all' : MPC announcements and press conferences, as in the paper; 'decisions'
opt.sterling      = 'sterling_usd';    % 'sterling_usd' : dollars per pound; 'sterling_eur' : euros per pound (from 1999)
opt.drop_dates    = {};                % dates left out of every run, e.g. {'2008-11-06'}
opt.bands  = 'bootstrap'; opt.levels = [68 90]; opt.bootstrap_draws = 300;
opt.first_year = 1997; opt.last_year = 2019; opt.lags = 12; opt.horizon = 36;
opt.make_figure = false; opt.show_figure = false; opt.save_table = false;

fx = opt.sterling; opt = rmfield(opt, 'sterling');
G = uk_ecb_order(struct('date_events', opt.events, 'make_figure', false, 'show_figure', false, 'save_table', false));
%       label                      ecb_days  only_dates
grp = {'days shared with the ECB', 'only',   {};
       'baseline events',          'keep',   G.no_ecb_earlier_dates;
       'all events',               'keep',   {}};
ins = {'target', fx}; lab = {'target factor', strrep(fx, '_', ' ')};
R = cell(size(grp, 1), numel(ins)); O = R; L = {};
for i = 1:size(grp, 1)
    for j = 1:numel(ins)
        fprintf('\n========== %s, %s ==========\n', grp{i, 1}, lab{j});
        a = opt; a.ecb_days = grp{i, 2}; a.only_dates = grp{i, 3}; a.instrument = ins{j}; [R{i, j}, O{i, j}] = uk_braun_var(a);
        ir = R{i, j}.irf; lo = R{i, j}.lo(:, :, 1); hi = R{i, j}.hi(:, :, 1); jf = 1 + 6 * (j == 2);     % first stage on Bank Rate, or on the sterling index
        L{end + 1} = sprintf('%-26s %-14s %6d %6.1f | %+7.3f %+7.3f [%+.2f,%+.2f] %+7.3f [%+.2f,%+.2f] | %+6.2f %+6.2f [%+.2f,%+.2f] | %+7.3f [%+.2f,%+.2f] | %+6.2f [%+.2f,%+.2f] | %+7.3f %+7.3f', grp{i, 1}, lab{j}, ...
            numel(O{i, j}.events_used), O{i, j}.F(jf), ir(7, 6), ir(13, 6), lo(13, 6), hi(13, 6), ir(25, 6), lo(25, 6), hi(25, 6), ir(1, 7), ir(3, 7), lo(3, 7), hi(3, 7), ir(13, 5), lo(13, 5), hi(13, 5), ...
            ir(1, 4), lo(1, 4), hi(1, 4), ir(1, 1), ir(1, 2)); %#ok<SAGROW>
    end
end
fprintf('\nResponses to a shock of one standard deviation (%d%% bands in brackets). F: first stage on Bank Rate (target factor) or on the sterling index (pound)\n', opt.levels(1));
fprintf('%-26s %-14s %6s %6s | %7s %-21s %-21s | %6s %-20s | %-22s | %-20s | %7s %7s\n', 'events', 'instrument', 'number', 'F', 'CPI 6m', 'CPI 12 months', 'CPI 24 months', 'ERI 0m', 'ERI 2 months', 'GDP 12 months', 'FTSE 0 months', 'Bank R.', '1y gilt');
fprintf('%s\n', L{:});
uk_braun_compare(R{1, 2}, R{1, 1}, {sprintf('instrument: the pound in the window (%s)', lab{2}), 'instrument: the target factor'}, ...
    struct('name', 'uk_braun_sterling_shared', 'show_figure', true, 'second_bands', true, 'title', 'Days shared with the ECB: the pound and the target factor as instruments'));
uk_braun_compare(R{1, 2}, R{2, 2}, {sprintf('days shared with the ECB (%d events)', numel(O{1, 2}.events_used)), sprintf('baseline (%d events)', numel(O{2, 2}.events_used))}, ...
    struct('name', 'uk_braun_sterling_shared_baseline', 'show_figure', true, 'second_bands', true, 'title', 'The pound as instrument: days shared with the ECB and the baseline'));
