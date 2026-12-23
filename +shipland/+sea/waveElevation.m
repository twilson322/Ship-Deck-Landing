function elevation = waveElevation(sea, time, frequency)
%WAVEELEVATION Water surface height (m, up positive) at the ship's mean center of gravity at times
%   t. frequency selects the clock the waves are seen with: sea.frequency_radps for a fixed point,
%   or the encounter frequencies for a point moving with the ship.
if nargin < 3
    frequency = sea.frequency_radps;
end
amplitude = sea.amplitude_m .* exp(1i * sea.phase_rad);
elevation = real(shipland.sea.sumOfSinusoids(amplitude, frequency, time));
end
