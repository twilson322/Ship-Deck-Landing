function [low, high] = synthesisBand(p)
%SYNTHESISBAND Wave frequencies (rad/s) that hold all but p.sea.omittedEnergyFraction of the wave energy,
%   with half of the omitted energy below the band and half above it.
peak = 2 * pi / p.sea.peakPeriod_s;
omega = peak * linspace(0.2, 50, 200000)';
cumulative = cumtrapz(omega, shipland.sea.jonswapSpectrum(omega, p));
cumulative = cumulative / (p.sea.significantWaveHeight_m^2 / 16);
tail = p.sea.omittedEnergyFraction / 2;
[cumulative, unique] = uniqueValues(cumulative);
low = interp1(cumulative, omega(unique), tail);
high = interp1(cumulative, omega(unique), 1 - tail);
end

function [values, kept] = uniqueValues(values)
% The cumulative energy is flat where the spectrum underflows to zero; interp1 needs strictly increasing points.
kept = [true; diff(values) > 0];
values = values(kept);
end
