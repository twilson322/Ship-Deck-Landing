function testWaveDirectionsFollowSpreading()
%Component directions follow the cos^n spreading (Kolmogorov-Smirnov test at the 1% level), the
%spreading integrates to one, a long-crested sea sends every wave in the mean direction, and
%spreading gives roll in head seas, where a long-crested sea gives none.
parameters = shipland.defaultParameters();
angle = linspace(-pi / 2, pi / 2, 20001);
assert(abs(trapz(angle, shipland.sea.directionalSpreading(angle, parameters)) - 1) < 1e-8, ...
    'spreading does not integrate to one');

sea = shipland.sea.synthesizeSea(parameters);
sorted = sort(sea.directionOffset_rad);
expected = interp1(angle, cumtrapz(angle, shipland.sea.directionalSpreading(angle, parameters)), ...
    sorted);
empirical = (1:numel(sorted))' / numel(sorted);
distance = max(max(abs(empirical - expected)), max(abs(empirical - 1 / numel(sorted) - expected)));
assert(distance < 1.63 / sqrt(numel(sorted)), ...
    'directions do not follow the spreading (KS distance %.3f)', distance);

parameters.ship.waveHeading_rad = pi;
spread = shipland.analysis.spectralPrediction(parameters);
assert(spread.roll_rad > deg2rad(0.5), 'a spread sea should roll the ship in head seas');
parameters.sea.spreadingExponent = Inf;
longCrested = shipland.sea.synthesizeSea(parameters);
assert(all(longCrested.directionOffset_rad == 0), 'a long-crested sea should have one direction');
longCrestedPrediction = shipland.analysis.spectralPrediction(parameters);
assert(longCrestedPrediction.roll_rad < 1e-12, 'a long-crested head sea should not roll the ship');
end
