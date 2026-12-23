function sea = synthesizeSea(parameters, variant)
%SYNTHESIZESEA Amplitude, frequency, phase and direction of each wave component of an irregular
%   JONSWAP sea. The band is cut into parameters.sea.frequencySlices equal slices, and each slice
%   into parameters.sea.directionsPerSlice directions of equal energy. One component sits in each
%   slice and direction band, at a random frequency inside its slice and a random direction inside
%   its band, so the sum never repeats and every slice covers the whole spread of directions. Each
%   component also gets a random phase and a Rayleigh-distributed amplitude, which makes the surface
%   a Gaussian process with natural wave groups. Fixed amplitudes sqrt(2 S dw) would make records
%   too alike (Tucker, Challenor and Carter, 1984).
%
%   variant changes one choice, to show what it prevents. 'standard' (default) is the sea described
%   above. 'evenSpacing' puts every component at the center of its slice, and that sea's wave groups
%   repeat every 2 pi / (slice width) seconds. 'fixedAmplitudes' drops the Rayleigh factor.
if nargin < 2
    variant = 'standard';
end
if ~any(strcmp(variant, {'standard', 'evenSpacing', 'fixedAmplitudes'}))
    error('shipland:badArgument', ...
        'variant must be ''standard'', ''evenSpacing'' or ''fixedAmplitudes''');
end
[low, high] = shipland.sea.synthesisBand(parameters);
slices = parameters.sea.frequencySlices;
directions = parameters.sea.directionsPerSlice;
count = slices * directions;
width = (high - low) / slices;
slice = floor((0:count - 1)' / directions);
directionBand = mod((0:count - 1)', directions);
sliceStart = low + width * slice;

[offsets, state] = shipland.random.uniform(shipland.random.seedStream(parameters.sea.seed), count);
[phaseDraws, state] = shipland.random.uniform(state, count);
[rayleighDraws, state] = shipland.random.uniform(state, count);
rayleighFactor = sqrt(-log(rayleighDraws));
directionDraws = shipland.random.uniform(state, count);
if strcmp(variant, 'evenSpacing')
    frequency = sliceStart + width / 2;
else
    frequency = sliceStart + width * offsets;
end
if strcmp(variant, 'fixedAmplitudes')
    rayleighFactor(:) = 1;
end

sea.frequency_radps = frequency;
sea.amplitude_m = sqrt(2 * shipland.sea.jonswapSpectrum(frequency, parameters) * width / ...
    directions) .* rayleighFactor;
sea.phase_rad = 2 * pi * phaseDraws;
sea.wavenumber_radpm = frequency.^2 / parameters.environment.gravity_mps2;
sea.directionOffset_rad = drawDirections((directionBand + directionDraws) / directions, parameters);
sea.sliceWidth_radps = width;
end

function offset = drawDirections(quantile, parameters)
% Inverse of the cumulative spreading distribution, tabulated finely enough that interpolation error
% is far below the spread itself.
if isinf(parameters.sea.spreadingExponent)
    offset = zeros(size(quantile));
    return
end
angle = linspace(-pi / 2, pi / 2, 20001)';
cumulative = cumtrapz(angle, shipland.sea.directionalSpreading(angle, parameters));
cumulative = cumulative / cumulative(end);
kept = [true; diff(cumulative) > 0];
offset = interp1(cumulative(kept), angle(kept), quantile);
end
