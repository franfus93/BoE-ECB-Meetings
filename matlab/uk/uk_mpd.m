function E = uk_mpd(P)
% UK_MPD  UK Monetary Policy Event-Study Database (Braun, Miranda-Agrippino and
% Saha 2025): event dates, MPC flag, window surprises and the target, path and
% QE factors. E.col(name) returns a column of the 'surprises' sheet.
[h, r] = read_xlsx_sheet(fullfile(P.data, 'UK-MPD.xlsx'), 'surprises');
[hf, rf] = read_xlsx_sheet(fullfile(P.data, 'UK-MPD.xlsx'), 'factors');
s = xcol(h, r, 'Datetime');
if ~any(isfinite(s)), error('mpf:ukmpd', 'UK-MPD.xlsx: the Datetime column of the surprises sheet could not be read'); end
 E.dd = floor(excel2datenum(s)); E.dd(~isfinite(s)) = datenum(2100, 1, 1);
E.isMPC = xcol(h, r, 'isMPC') == 1;
E.T = xcol(hf, rf, 'Target'); E.P = xcol(hf, rf, 'Path'); E.Q = xcol(hf, rf, 'QE');
E.hdr = h; E.raw = r; E.col = @(nm) xcol(h, r, nm);
end
