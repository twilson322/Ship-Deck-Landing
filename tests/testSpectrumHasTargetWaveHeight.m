function testSpectrumHasTargetWaveHeight()
%The spectrum's area gives the target significant wave height, it peaks at the peak period, a peak
%enhancement of 1 gives the Pierson-Moskowitz shape, and the synthesis band leaves out only the
%requested share of the energy.
p = shipland.defaultParameters();
peak = 2 * pi / p.sea.peakPeriod_s;
omega = linspace(0.01, 30, 600000)';
density = shipland.sea.jonswapSpectrum(omega, p);
assert(abs(4 * sqrt(trapz(omega, density)) / p.sea.significantWaveHeight_m - 1) < 1e-5, 'area does not give the target wave height');
[~, top] = max(density);
assert(abs(omega(top) - peak) < 2 * (omega(2) - omega(1)), 'spectrum does not peak at the peak frequency');

p.sea.peakEnhancement = 1;
moskowitz = omega.^-5 .* exp(-1.25 * (peak ./ omega).^4);
significant = moskowitz > 1e-9 * max(moskowitz);
ratio = shipland.sea.jonswapSpectrum(omega(significant), p) ./ moskowitz(significant);
assert(max(ratio) / min(ratio) - 1 < 1e-9, 'a peak enhancement of 1 should give the Pierson-Moskowitz shape');

p = shipland.defaultParameters();
[low, high] = shipland.sea.synthesisBand(p);
inside = omega >= low & omega <= high;
kept = trapz(omega(inside), density(inside)) / trapz(omega, density);
assert(abs(kept - (1 - p.sea.omittedEnergyFraction)) < 1e-4, 'synthesis band keeps %.5f of the energy', kept);
end
