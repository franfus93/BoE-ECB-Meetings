% BRAUN_VAR_ZERO  The proxy VAR of Braun, Miranda-Agrippino and Saha (2025) with
% the events on the day of an ECB decision set to zero in the instrument. The
% factors are those published in the UK-MPD, extracted from all events: the
% shared days are removed from the estimation of the VAR only. Choose the
% settings below, then press Run (F5).
%
% Compare with BRAUN_VAR_REEXTRACT, where the factors themselves are extracted
% again without the shared days.
%
% For each of the target, path and QE factors the run prints the first-stage
% statistics and the responses, opens two figures (this run with its bands; this
% run against the paper's specification with all events), and writes
%   results/figures/<name>_irf.png, results/output/<name>_irf.csv   this run
%   results/figures/<name>_vs_all.png                                the comparison
% It takes about a minute: three instruments, each against the paper's
% specification. It needs data/licensed/bbg_lc61.csv.
clear opt
here = fileparts(mfilename('fullpath')); addpath(fullfile(here, 'matlab')); addpath(fullfile(here, 'matlab', 'util'));
mpf_setup();

%% 1. Instrument
instruments    = {'target', 'path', 'qe'};   % the factors used as instrument, one run each
                                % sign of the shock: Bank Rate rises on impact for target, the 1-year yield for path,
                                % the 10-year yield for QE. QE is estimated in the paper's QE system (online appendix,
                                % Figure D.5): the 10-year gilt yield in place of Bank Rate
opt.events     = 'all';         % 'all' : MPC announcements and press conferences, as in the paper; 'decisions' : announcements only;
                                % 'conferences' : press conferences only
opt.event_years   = [];         % [first last]: only events of these years, e.g. [1999 2014], when 123 of the 126 shared days fell
opt.exclude_years = [];         % years whose events are left out, e.g. 2008:2009 (the crisis); the VAR still covers first_year-last_year

%% 2. The days shared with the ECB: set to zero in the instrument
opt.factors  = 'database';      % the factors published in the UK-MPD (extracted from all events)
opt.ecb_days = 'drop';          % events on the day of an ECB decision are left out of the monthly instrument

%% 3. Other settings, as in braun_var.m
opt.zero_months = {};           % e.g. {'200811'}: the instrument set to zero in November 2008 as well
opt.bands  = 'bootstrap';       % 'bootstrap' | 'robust'
opt.levels = [68 90];
opt.bootstrap_draws = 1000;
opt.first_year = 1997; opt.last_year = 2019; opt.lags = 12; opt.horizon = 36;
opt.sign_variable = '';         % '' : Bank Rate rises on impact (the 1-year yield with path, the 10-year yield with QE)
opt.system = '';                % '' : the paper's systems ('qe' with the QE factor: 10-year yield in place of Bank Rate)
opt.ftse   = 'end_of_month';    % 'end_of_month' : UK-MD; 'monthly_mean' : mean of daily closes (lseg_daily.csv)

%% 4. Output
opt.make_figure = true; opt.show_figure = true; opt.save_table = true;
opt.name = '';                  % '' : built from the settings
compare_with_all_events = true; % second figure: this run against all events and the database factors

%% Run
res = struct('instrument', {}, 'F', {}, 'Fall', {}, 'R', {}, 'Rall', {});
for i = 1:numel(instruments)
    opt.instrument = instruments{i};
    fprintf('\n========== %s factor ==========\n', opt.instrument);
    [R, out] = uk_braun_var(opt); Rb = []; Fb = NaN(1, 2);
    if compare_with_all_events
        ob = opt; ob.ecb_days = 'keep'; ob.factors = 'database'; ob.zero_months = {}; ob.make_figure = false; ob.show_figure = false; ob.save_table = false; ob.name = 'tmp';
        lab_all = 'all events (the paper)'; if ~isempty(opt.event_years) || ~isempty(opt.exclude_years), lab_all = 'all events of the same years'; end
        fprintf('\n--- %s, database factors ---\n', lab_all); [Rb, outb] = uk_braun_var(ob); Fb = outb.F;
        uk_braun_compare(R, Rb, {'ECB days set to zero, database factors', lab_all}, ...
            struct('name', [out.name '_vs_all'], 'show_figure', opt.show_figure, 'title', sprintf('%s shock: shared days set to zero, against all events', opt.instrument)));
    end
    res(i) = struct('instrument', opt.instrument, 'F', out.F, 'Fall', Fb, 'R', R, 'Rall', Rb);
end

% summary: first stage and a few responses, all instruments
fprintf('\nfirst and second variables: Bank Rate and 1-year yield (10-year and 1-year yield for QE)\n');
fprintf('\n========== summary: ECB days set to zero, database factors ==========\n');
fprintf('%-8s %26s %26s\n', 'factor', 'robust F, 1st / 2nd var.', 'same, all events');
for i = 1:numel(res), fprintf('%-8s %15.1f / %-8.1f %15.1f / %-8.1f\n', res(i).instrument, res(i).F(1), res(i).F(2), res(i).Fall(1), res(i).Fall(2)); end
show = {'Consumer prices', [6 12 24]; 'Sterling index', [0 2 12]; 'GDP', [6 12]};
for v = 1:size(show, 1)
    j = find(strcmp(res(1).R.names, show{v, 1})); fprintf('\n%s (%s)\n', show{v, 1}, res(1).R.units{j});
    for i = 1:numel(res)
        fprintf('   %-7s', res(i).instrument);
        for h = show{v, 2}
            fprintf('  %2dm %+.3f [%+.2f,%+.2f]', h, res(i).R.irf(h + 1, j), res(i).R.lo(h + 1, j, end), res(i).R.hi(h + 1, j, end));
            if ~isempty(res(i).Rall), fprintf(' (all events %+.3f)', res(i).Rall.irf(h + 1, j)); end
        end
        fprintf('\n');
    end
end
