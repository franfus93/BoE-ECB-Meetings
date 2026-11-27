function dn = excel2datenum(serial)
% EXCEL2DATENUM  Excel serial date (1900 system) to MATLAB datenum.
dn = serial + 693960;
end
