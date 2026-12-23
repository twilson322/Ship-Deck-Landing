function [omega, density] = powerSpectrum(signal, sampleRate_Hz, segment_s)
%POWERSPECTRUM One-sided power spectral density of x in units^2 s/rad, at frequencies omega (rad/s).
%   Welch's method: Hann-windowed segments of segment_s seconds, overlapping by half, averaged. The
%   area under the result estimates the variance of x.
signal = signal(:) - mean(signal);
n = 2 * floor(round(segment_s * sampleRate_Hz) / 2);
window = 0.5 - 0.5 * cos(2 * pi * (0:n - 1)' / n);
starts = 1:n / 2:numel(signal) - n + 1;
power = zeros(n / 2 + 1, 1);
for first = starts
    transform = fft(window .* signal(first:first + n - 1));
    power = power + abs(transform(1:n / 2 + 1)).^2;
end
power = power / (numel(starts) * sampleRate_Hz * sum(window.^2));
power(2:end - 1) = 2 * power(2:end - 1);
omega = 2 * pi * sampleRate_Hz * (0:n / 2)' / n;
density = power / (2 * pi);
end
