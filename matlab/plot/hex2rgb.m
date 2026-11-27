function c = hex2rgb(h)
% HEX2RGB  '#RRGGBB' to an RGB triple in [0, 1].
h = strrep(h, '#', ''); c = [hex2dec(h(1:2)), hex2dec(h(3:4)), hex2dec(h(5:6))] / 255;
end
