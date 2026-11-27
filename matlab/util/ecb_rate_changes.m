function [dn, bp] = ecb_rate_changes()
% ECB_RATE_CHANGES  Days on which the ECB announced a change of its policy rate,
% 1999-2019, and the change in basis points: the rate on the main refinancing
% operations, or the deposit facility rate where only that rate changed
% (December 2015, September 2019). Source: ECB, "Key ECB interest rates"; the
% dates are those of the announcement and are all dates of the EA-MPD.
%   [dn, bp] = ecb_rate_changes()   dn: datenum; bp: change in basis points
R = [1999 4 8 -50; 1999 11 4 50; 2000 2 3 25; 2000 3 16 25; 2000 4 27 25; 2000 6 8 50; 2000 8 31 25; 2000 10 5 25; 2001 5 10 -25; 2001 8 30 -25; 2001 9 17 -50; ...
     2001 11 8 -50; 2002 12 5 -50; 2003 3 6 -25; 2003 6 5 -50; 2005 12 1 25; 2006 3 2 25; 2006 6 8 25; 2006 8 3 25; 2006 10 5 25; 2006 12 7 25; 2007 3 8 25; 2007 6 6 25; ...
     2008 7 3 25; 2008 10 8 -50; 2008 11 6 -50; 2008 12 4 -75; 2009 1 15 -50; 2009 3 5 -50; 2009 4 2 -25; 2009 5 7 -25; 2011 4 7 25; 2011 7 7 25; 2011 11 3 -25; 2011 12 8 -25; ...
     2012 7 5 -25; 2013 5 2 -25; 2013 11 7 -25; 2014 6 5 -10; 2014 9 4 -10; 2015 12 3 -10; 2016 3 10 -5; 2019 9 12 -10];
dn = datenum(R(:, 1), R(:, 2), R(:, 3)); bp = R(:, 4);
end
