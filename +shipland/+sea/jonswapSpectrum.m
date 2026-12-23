function density = jonswapSpectrum(omega, p)
%JONSWAPSPECTRUM One-sided wave height spectrum in m^2 s/rad at wave frequencies omega (rad/s).
%   The shape is JONSWAP. Its scale is set so the area under the whole spectrum, m0, gives the target
%   significant wave height through Hs = 4 sqrt(m0).
peak = 2 * pi / p.sea.peakPeriod_s;
area = integral(@(x) spectrumShape(x, 1, p.sea), 0, Inf, 'RelTol', 1e-10) / peak^4;
density = spectrumShape(omega, peak, p.sea) * (p.sea.significantWaveHeight_m^2 / 16) / area;
end

function shape = spectrumShape(omega, peak, sea)
width = sea.spectralWidthBelowPeak * ones(size(omega));
width(omega > peak) = sea.spectralWidthAbovePeak;
peakShape = sea.peakEnhancement .^ exp(-(omega - peak).^2 ./ (2 * width.^2 * peak^2));
shape = omega.^-5 .* exp(-1.25 * (peak ./ omega).^4) .* peakShape;
shape(omega <= 0) = 0;
end
