function testSumOfSinusoidsMatchesDirectSum()
%The blockwise sum equals the direct sum of exponentials on an even time grid that does not start at
%zero, which takes the shortcut, and on an uneven grid, which does not.
frequency = linspace(0.3, 4, 300)';
amplitudes = [cos(7 * frequency) + 1i * sin(3 * frequency), frequency.^-2];
evenGrid = 1234.5 + (0:3000) * 0.25;
unevenGrid = 1234.5 + cumsum(0.1 + 0.3 * abs(sin(1:3000)));
for grid = {evenGrid, unevenGrid}
    time = grid{1};
    direct = amplitudes.' * exp(1i * frequency * time);
    blockwise = shipland.sea.sumOfSinusoids(amplitudes, frequency, time);
    assert(max(abs(blockwise(:) - direct(:))) < 1e-9 * max(abs(direct(:))), ...
        'blockwise sum differs from the direct sum');
end
end
