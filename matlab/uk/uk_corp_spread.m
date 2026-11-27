function s = uk_corp_spread(P, ym)
% UK_CORP_SPREAD  Sterling non-financial corporate spread (pp): BofA Merrill Lynch
% sterling industrials OAS (Bank of England) to December 2016, extended with the
% Bloomberg Sterling Aggregate Corporate OAS (LC61OAS) rescaled on 2015-2016.
% The Bloomberg series is licensed (data/licensed/bbg_lc61.csv).
B = read_table_csv(fullfile(P.derived, 'uk_corp_oas_boe.csv'));
G = read_table_csv(fullfile(P.licensed, 'bbg_lc61.csv'));
kb = 100 * tcol(B, 'year') + tcol(B, 'month'); vb = tcol(B, 'oas');
kg = 100 * tcol(G, 'year') + tcol(G, 'month'); vg = 100 * tcol(G, 'oas');
ov = ym_range(2015, 1, 2016, 12); f = mean(lookup_ym(kb, vb, ov) ./ lookup_ym(kg, vg, ov));
k = kb; v = vb; ext = kg > 201612; k = [k; kg(ext)]; v = [v; f * vg(ext)];
s = lookup_ym(k, v, ym) / 100;
end
