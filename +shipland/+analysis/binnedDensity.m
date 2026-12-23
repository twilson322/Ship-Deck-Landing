function density = binnedDensity(frequency, energy, binWidth)
%BINNEDDENSITY Spectral density at frequencies 0, binWidth, 2 binWidth, ... from energy (m^2)
%   carried at arbitrary frequencies. Waves that meet the ship at the same encounter frequency,
%   including overtaken waves folded onto positive frequencies, add up in the same bin. Each
%   sample's energy is shared between the two nearest bins in proportion to its distance, so the
%   uneven number of samples per bin does not show up as ripple.
frequency = frequency(:);
energy = energy(:);
position = frequency / binWidth;
lower = floor(position);
upperShare = position - lower;
count = max(lower) + 2;
density = (accumarray(lower + 1, energy .* (1 - upperShare), [count, 1]) ...
         + accumarray(lower + 2, energy .* upperShare, [count, 1])) / binWidth;
end
