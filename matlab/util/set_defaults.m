function opt = set_defaults(opt, def)
% SET_DEFAULTS  Fill the fields of DEF missing from OPT.
if isempty(opt), opt = struct(); end
f = fieldnames(def);
for i = 1:numel(f), if ~isfield(opt, f{i}), opt.(f{i}) = def.(f{i}); end, end
end
