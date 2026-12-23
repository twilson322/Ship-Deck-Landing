function model = fitDeckModel(frequency, density, parameters)
%FITDECKMODEL A linear model of one deck coordinate for the Kalman filter: a bank of lightly damped
%   oscillators, each driven by white noise, whose summed spectrum matches density. Mode frequencies
%   are spaced evenly on a log scale across the band where density holds at least
%   parameters.navigation.modelBandFloor of its peak, and each mode's damping makes its half-power
%   width equal to the spacing, so neighbors overlap without gaps. Mode strengths come from a
%   non-negative least squares fit of the summed spectrum to density.
%
%   Mode k obeys x'' + 2 zeta w_k x' + w_k^2 x = noise with intensity sigma_k^2, whose one-sided
%   spectrum is (sigma_k^2 / pi) / ((w_k^2 - w^2)^2 + (2 zeta w_k w)^2). The coordinate is the sum
%   of the modes' x, and its rate the sum of their x'.
frequency = frequency(:);
density = density(:);
inBand = find(density >= parameters.navigation.modelBandFloor * max(density));
low = frequency(inBand(1));
high = frequency(inBand(end));
count = parameters.navigation.modeCount;
modeFrequency = low * (high / low) .^ ((0:count - 1)' / (count - 1));
damping = ((high / low)^(1 / (count - 1)) - 1) / 2;

shape = 1 ./ ((modeFrequency'.^2 - frequency.^2).^2 + ...
    (2 * damping * modeFrequency' .* frequency).^2);
strength = lsqnonneg(shape, density);

states = 2 * count;
model.modeFrequency_radps = modeFrequency;
model.dampingRatio = damping;
model.noiseIntensity = pi * strength;
model.A = zeros(states);
model.noiseInput = zeros(states, count);
for k = 1:count
    rows = 2 * k - 1:2 * k;
    model.A(rows, rows) = [0, 1; -modeFrequency(k)^2, -2 * damping * modeFrequency(k)];
    model.noiseInput(2 * k, k) = 1;
end
model.Q = model.noiseInput * diag(model.noiseIntensity) * model.noiseInput';
model.positionRow = repmat([1, 0], 1, count);
model.velocityRow = repmat([0, 1], 1, count);
% Stationary covariance of each mode: var(x) = sigma^2 / (4 zeta w^3), var(x') = sigma^2 / (4 zeta
% w).
stationary = [model.noiseIntensity ./ (4 * damping * modeFrequency.^3), ...
    model.noiseIntensity ./ (4 * damping * modeFrequency)]';
model.stationaryCovariance = diag(stationary(:));
model.fittedDensity = shape * strength;
model.targetDensity = density;
model.frequency_radps = frequency;
end
