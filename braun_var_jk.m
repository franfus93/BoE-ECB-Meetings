% BRAUN_VAR_JK  The "poor man's sign restriction" of Jarocinski and Karadi (2020)
% for the Bank of England, on the days shared with the ECB and on the other days.
% Each MPC announcement is classified by the window moves of the rate surprise
% and of the stock index: opposite directions = monetary policy, same direction
% = central bank information. The target factor of each group is then the
% instrument in the proxy VAR of Braun, Miranda-Agrippino and Saha (2025).
% Choose the settings below, then press Run (F5).
%
% The run estimates four versions (policy and information, shared days and other
% days), prints the number of events, the first stage and the responses side by
% side, and draws two figures: the policy shock on other days against shared
% days, and the same for the information shock. It writes
%   results/figures/uk_braun_jk_policy.png, uk_braun_jk_information.png
% (with _FTMC, _ev1999_2014, _no2008_2009 added to the names as the options
% require). It takes about two minutes and needs data/licensed/bbg_lc61.csv.
% In both shocks Bank Rate rises on impact.
clear opt
here = fileparts(mfilename('fullpath')); addpath(fullfile(here, 'matlab')); addpath(fullfile(here, 'matlab', 'util'));
mpf_setup();

%% 1. Classification
opt.instrument = 'target';      % 'target' | 'path' | 'qe'
opt.jk_stock   = '.FTAS';       % '.FTAS' : FTSE All-Share (the index of the VAR); '.FTMC' : FTSE 250; '.FTSE' : FTSE 100
opt.jk_rate    = 'factor';      % 'factor' : the sign of the instrument itself; or a UK-MPD column, e.g. 'FSScm1'
opt.events     = 'decisions';   % 'decisions' : MPC announcements (only two press conferences are on a shared day); 'all'
opt.event_years   = [];         % [first last]: only events of these years, e.g. [1999 2014]; [] = all years
opt.exclude_years = [];         % years whose events are left out, e.g. 2008:2009; [] = none
opt.zero_months   = {};         % months with the instrument set to zero, e.g. {'200811'}

%% 2. Other settings, as in braun_var.m
opt.bands  = 'bootstrap'; opt.levels = [68 90]; opt.bootstrap_draws = 500;
opt.first_year = 1997; opt.last_year = 2019; opt.lags = 12; opt.horizon = 36;
opt.make_figure = false;        % the figure of each version with its bands
opt.show_figure = false; opt.save_table = false; opt.name = '';

%% Run
tag = ''; ey = opt.event_years; xy = opt.exclude_years(:)';
if ~strcmp(opt.jk_stock, '.FTAS'), tag = ['_' strrep(opt.jk_stock, '.', '')]; end
if ~isempty(ey), tag = sprintf('%s_ev%d_%d', tag, ey(1), ey(end)); end
if ~isempty(xy), tag = [tag '_no' strjoin(arrayfun(@num2str, xy, 'UniformOutput', false), '_')]; end
V = {'policy, shared days', 'policy', 'only'; 'policy, other days', 'policy', 'drop'; 'information, shared days', 'information', 'only'; 'information, other days', 'information', 'drop'};
R = cell(4, 1); O = R;
for i = 1:4
    fprintf('\n========== %s ==========\n', V{i, 1});
    a = opt; a.jk_split = V{i, 2}; a.ecb_days = V{i, 3}; [R{i}, O{i}] = uk_braun_var(a);
end
fprintf('\n%s shock by the poor man''s sign restriction (%s): responses to a shock of one standard deviation%s\n', opt.instrument, opt.jk_stock, period_text(opt, ey, xy));
fprintf('%-26s %6s %6s | %-23s | %-23s | %-15s | %-15s | %8s\n', '', '', '', 'consumer prices (%)', 'sterling index (%)', 'GDP (%)', 'FTSE (%)', '1y gilt');
fprintf('%-26s %6s %6s | %7s %7s %7s | %7s %7s %7s | %7s %7s | %7s %7s | %8s\n', 'announcements', 'events', 'F', '6m', '12m', '24m', '0m', '2m', '12m', '0m', '12m', '0m', '12m', '0m');
for i = 1:4
    ir = R{i}.irf;
    fprintf('%-26s %6d %6.1f | %+7.3f %+7.3f %+7.3f | %+7.2f %+7.2f %+7.2f | %+7.3f %+7.3f | %+7.2f %+7.2f | %+8.3f\n', V{i, 1}, numel(O{i}.events_used), O{i}.F(1), ...
            ir(7, 6), ir(13, 6), ir(25, 6), ir(1, 7), ir(3, 7), ir(13, 7), ir(1, 5), ir(13, 5), ir(1, 4), ir(13, 4), ir(1, 2));
end
uk_braun_compare(R{2}, R{1}, {sprintf('other days (%d events)', numel(O{2}.events_used)), sprintf('shared days (%d events)', numel(O{1}.events_used))}, ...
    struct('name', ['uk_braun_jk_policy' tag], 'show_figure', true, 'second_bands', true, 'title', sprintf('Policy shock (rates and stocks in opposite directions): other days and shared days%s', period_text(opt, ey, xy))));
uk_braun_compare(R{4}, R{3}, {sprintf('other days (%d events)', numel(O{4}.events_used)), sprintf('shared days (%d events)', numel(O{3}.events_used))}, ...
    struct('name', ['uk_braun_jk_information' tag], 'show_figure', true, 'second_bands', true, 'title', sprintf('Information shock (rates and stocks the same way): other days and shared days%s', period_text(opt, ey, xy))));
