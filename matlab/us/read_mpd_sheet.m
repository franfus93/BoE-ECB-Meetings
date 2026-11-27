function E = read_mpd_sheet(file, sheet, datecol)
% READ_MPD_SHEET  Event rows of a US-MPD or EA-MPD worksheet (rows whose first
% cell is a date). E.dn: event dates; E.v(name): numeric column (NaN if absent).
[h, r] = read_xlsx_sheet(file, sheet); d = xcol(h, r, datecol); keep = isfinite(d) & d > 1000;
if ~any(keep), error('mpf:mpd', '%s: no dates read from column %s of sheet %s', file, datecol, sheet); end
r = r(keep, :); E.dn = floor(excel2datenum(d(keep))); E.hdr = h; E.raw = r; E.v = @(nm) xcol(h, r, nm);
end
