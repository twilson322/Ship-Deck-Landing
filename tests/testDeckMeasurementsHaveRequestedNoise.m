function testDeckMeasurementsHaveRequestedNoise()
%In a calm sea the measured deck signals are pure sensor noise with the standard deviations set in
%the parameters, the same seed gives the same noise, and a different seed gives different noise.
parameters = shipland.defaultParameters();
parameters.sea.frequencySlices = 10;
parameters.sea.directionsPerSlice = 1;
motion = shipland.ship.shipMotion(shipland.sea.synthesizeSea(parameters), parameters);
motion.heave_m(:) = 0;
motion.roll_rad(:) = 0;
motion.pitch_rad(:) = 0;
time = (0:0.5:2000)';
measured = shipland.predict.deckMeasurements(motion, time, parameters, 4);
expected = [parameters.prediction.heightNoise_m, parameters.prediction.speedNoise_mps, ...
    parameters.prediction.attitudeNoise_rad, parameters.prediction.attitudeNoise_rad];
actual = [std(measured.height_m), std(measured.riseSpeed_mps), std(measured.roll_rad), ...
    std(measured.pitch_rad)];
assert(all(abs(actual ./ expected - 1) < 0.05), 'measurement noise levels are wrong');
again = shipland.predict.deckMeasurements(motion, time, parameters, 4);
other = shipland.predict.deckMeasurements(motion, time, parameters, 5);
assert(isequal(again.height_m, measured.height_m), 'the same seed gave different noise');
correlation = corrcoef(other.height_m, measured.height_m);
assert(abs(correlation(1, 2)) < 0.1, 'different seeds gave correlated noise');
end
