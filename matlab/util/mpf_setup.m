function P = mpf_setup()
% MPF_SETUP  Add the function folders to the path and return the main paths.
%   P.root, P.data, P.derived, P.licensed, P.raw, P.figures, P.output
r = mpf_root(); m = fullfile(r, 'matlab');
for d = {'util', 'core', 'uk', 'us', 'plot', 'diagnostics'}
    if exist(fullfile(m, d{1}), 'dir'), addpath(fullfile(m, d{1})); end
end

P.root = r; P.data = fullfile(r, 'data'); P.derived = fullfile(r, 'data', 'derived');
P.licensed = fullfile(r, 'data', 'licensed'); P.raw = fullfile(r, 'data', 'raw');
P.figures = fullfile(r, 'results', 'figures'); P.output = fullfile(r, 'results', 'output');
if ~exist(P.figures, 'dir'), mkdir(P.figures); end
if ~exist(P.output, 'dir'), mkdir(P.output); end
end
