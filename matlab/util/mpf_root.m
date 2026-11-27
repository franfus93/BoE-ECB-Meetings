function r = mpf_root()
% MPF_ROOT  Repository root (the folder that contains matlab/).
r = fileparts(fileparts(fileparts(mfilename('fullpath'))));
end
