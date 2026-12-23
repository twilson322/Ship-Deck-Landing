function testRandomSpacingPreventsRepetition()
%A sea with evenly spaced components repeats its wave groups every 2 pi / slice width; placing each
%component at a random frequency inside its slice removes the repeat.
p = shipland.defaultParameters();
even = shipland.sea.synthesizeSea(p, 'evenSpacing');
random = shipland.sea.synthesizeSea(p);
period = 2 * pi / even.sliceWidth_radps;
t = 0:1 / p.study.sampleRate_Hz:period;
assert(matchAfter(even, t, period) > 0.999, 'evenly spaced sea did not repeat after %.0f s', period);
% A random sea's match at long lags is not zero but sampling noise, about 0.1 for this record length.
assert(matchAfter(random, t, period) < 0.3, 'randomly spaced sea repeated after %.0f s', period);
end

function match = matchAfter(sea, t, lag)
% Magnitude of the correlation between the sea's complex envelope now and lag seconds later.
amplitude = sea.amplitude_m .* exp(1i * sea.phase_rad);
now = shipland.sea.sumOfSinusoids(amplitude, sea.frequency_radps, t);
later = shipland.sea.sumOfSinusoids(amplitude, sea.frequency_radps, t + lag);
match = abs(sum(later .* conj(now))) / sqrt(sum(abs(now).^2) * sum(abs(later).^2));
end
