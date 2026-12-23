function peak = spectrumPeak(frequency, density)
%SPECTRUMPEAK Frequency of a spectrum's maximum, found to a fraction of a bin as the vertex of the
%   parabola through the highest bin and its two neighbors. Assumes evenly spaced frequencies.
[~, top] = max(density);
around = density(top - 1:top + 1);
offset = 0.5 * (around(1) - around(3)) / (around(1) - 2 * around(2) + around(3));
peak = frequency(top) + offset * (frequency(2) - frequency(1));
end
