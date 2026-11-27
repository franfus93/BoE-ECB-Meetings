function T = uk_braun_months(R, out, opt)
% UK_BRAUN_MONTHS  Which months carry a response of the proxy VAR? An exact
% decomposition of the responses of UK_BRAUN_VAR into the contribution of each
% month of the sample.
%
%   T = uk_braun_months(R, out, opt)
%   R, out   the two outputs of UK_BRAUN_VAR (or EA_PROXY_VAR)
%   opt      label [''], shown in the heading; top [5]: months listed per
%            response; periods: cell array of [first last] years for the shares
%            by period [{[1997 2000], [2001 2005], [2006 2008], [2009 2014],
%            [2015 2019]}]; responses: rows {variable number, horizon in months}
%            [CPI at 12 and 24, FTSE at 0, sterling at 2, GDP at 12, the first
%            variable at 0]
%
% The impact responses are proportional to the sum over months of the instrument
% times the VAR residuals of the month, so the response of variable i at horizon
% h is the sum over months of
%       instrument(t) * [C(h) * residuals(t)](i) / scale,
% where C(h) propagates the residuals of the month through the VAR. The second
% factor is how the VAR expects everything that happened in month t to move
% variable i after h months. A month contributes with the sign of the response
% when its instrument and that propagation have the same sign. The shares add to
% 100%, with large offsetting entries when the response is a small net sum.
%
%   T   one struct per response: name, horizon, response, months (yyyymm),
%       share (of each month, adding to 1), instrument (monthly, basis points),
%       by_period, corr (between the instrument and the propagation over the
%       months with a non-zero instrument), same_sign, months_for_half
if nargin < 3 || isempty(opt), opt = struct(); end
opt = set_defaults(opt, struct('label', '', 'top', 5, 'periods', {{[1997 2000], [2001 2005], [2006 2008], [2009 2014], [2015 2019]}}, 'responses', {{6, 12; 6, 24; 4, 0; 7, 2; 5, 12; 1, 0}}));
B = out.B; U = out.residuals; [Te, n] = size(U); p = (size(B, 1) - 1) / n; m = out.instrument(:); m = m(end - Te + 1:end); ym = out.ym(:); ym = ym(end - Te + 1:end); yr = floor(ym / 100);
Ac = zeros(n * p); Ac(1:n, :) = B(2:end, :)'; if p > 1, Ac(n + 1:end, 1:n * (p - 1)) = eye(n * (p - 1)); end
fprintf('\nMonths behind the responses%s (%d months with a non-zero instrument)\n', iff(isempty(opt.label), '', [': ' opt.label]), sum(m ~= 0));
T = struct('name', {}, 'horizon', {}, 'response', {}, 'months', {}, 'share', {}, 'instrument', {}, 'by_period', {}, 'corr', {}, 'same_sign', {}, 'months_for_half', {});
for q = 1:size(opt.responses, 1)
    i = opt.responses{q, 1}; h = opt.responses{q, 2}; Ah = Ac ^ h; C = Ah(1:n, 1:n); fut = U * C(i, :)'; c = fut .* m; tot = sum(c); sh = c / tot;
    [sa, o] = sort(abs(c), 'descend'); k = m ~= 0; bp = cellfun(@(pp) sum(sh(yr >= pp(1) & yr <= pp(end))), opt.periods);
    r = struct('name', R.names{i}, 'horizon', h, 'response', R.irf(h + 1, i), 'months', ym, 'share', sh, 'instrument', 100 * m, 'by_period', bp, 'corr', corr1(m(k), fut(k)), ...
               'same_sign', mean(sign(m(k)) == sign(fut(k))), 'months_for_half', find(cumsum(sa) >= 0.5 * sum(sa), 1)); T(end + 1) = r; %#ok<AGROW>
    fprintf('  %s at %d months: response %+.3f; half of the absolute contributions in %d months; instrument and propagation: correlation %+.2f, same sign in %.0f%% of the months\n', ...
            r.name, h, r.response, r.months_for_half, r.corr, 100 * r.same_sign);
    fprintf('    largest months: %s\n', strjoin(arrayfun(@(j) sprintf('%d %+.0f%% (instrument %+.0f bp)', ym(j), 100 * sh(j), 100 * m(j)), o(1:min(opt.top, end))', 'UniformOutput', false), '; '));
    fprintf('    by period: %s\n', strjoin(cellfun(@(pp, v) sprintf('%d-%d %+.0f%%', pp(1), pp(end), 100 * v), opt.periods, num2cell(bp), 'UniformOutput', false), '; '));
end
end

function s = iff(c, a, b)
if c, s = a; else, s = b; end
end
