function [A, names] = uk_daily_surprises(E, P)
% UK_DAILY_SURPRISES  The seven rates behind the factors of the UK-MPD, measured
% over the whole day of each event instead of the 30-minute window.
%
%   [A, names] = uk_daily_surprises(E, P)
%   E   the UK-MPD as read by UK_MPD;  P   the paths of MPF_SETUP
%   A   one row per event, seven columns in the order of UK_FACTORS, in
%       percentage points like the window surprises of the UK-MPD:
%       1-4  forward rates of the Bank of England bank liability curve at 3, 6,
%            9 and 12 months, the daily counterpart of the four short-sterling
%            futures. That curve is read before the noon announcement, so the
%            change is taken from the reading of the day to the reading of the
%            next trading day
%       5-7  2-, 5- and 10-year yields of the Bank of England nominal spot curve,
%            from the close before the event to the close of the day
%
% Where an announcement and a press conference fall on the same date, the day's
% change goes to the announcement and the press conference is left empty (NaN),
% so that the day is counted once. The bank liability curve ends in 2021.
%
% A daily change holds everything that moved UK rates that day: on the days
% shared with the ECB it includes the ECB's decision and press conference.
Ts = read_table_csv(fullfile(P.data, 'derived', 'uk_yc_short_daily.csv')); Tr = read_table_csv(fullfile(P.data, 'derived', 'uk_yc_real_daily.csv'));
src = {Ts, 'bf0.25', 1; Ts, 'bf0.5', 1; Ts, 'bf0.75', 1; Ts, 'bf1.0', 1; Tr, 'ns2', 0; Tr, 'ns5', 0; Tr, 'ns10', 0};
names = {'forward 3 months (next day)', 'forward 6 months (next day)', 'forward 9 months (next day)', 'forward 12 months (next day)', 'gilt 2 years', 'gilt 5 years', 'gilt 10 years'};
dd = E.dd(:); n = numel(dd); A = nan(n, 7);
for j = 1:7
    [k, v] = tseries(src{j, 1}, src{j, 2}); ok = isfinite(k) & isfinite(v); k = k(ok); v = v(ok); [k, o] = sort(k); v = v(o); h = src{j, 3};
    [tf, i] = ismember(dd, k);
    for r = find(tf(:) & i(:) > 1 & i(:) + h <= numel(k))'
        if k(i(r) + h) - k(i(r) + h - 1) <= 5, A(r, j) = v(i(r) + h) - v(i(r) + h - 1); end   % one trading day, at most a long weekend apart
    end
end
isMPC = E.isMPC(:);
for r = find(~isMPC)', if any(dd == dd(r) & isMPC), A(r, :) = NaN; end, end
end
