function testDeckMeasurementsHaveRequestedNoise()
%In a calm sea the measured deck signals are pure sensor noise with the standard deviations set in
%the parameters, the same seed gives the same noise, and a different seed gives different noise.
p = shipland.defaultParameters();
p.sea.frequencySlices = 10;
p.sea.directionsPerSlice = 1;
motion = shipland.ship.shipMotion(shipland.sea.synthesizeSea(p), p);
motion.heave_m(:) = 0;
motion.roll_rad(:) = 0;
motion.pitch_rad(:) = 0;
t = (0:0.5:2000)';
measured = shipland.predict.deckMeasurements(motion, t, p, 4);
expected = [p.prediction.heightNoise_m, p.prediction.speedNoise_mps, p.prediction.attitudeNoise_rad, p.prediction.attitudeNoise_rad];
actual = [std(measured.height_m), std(measured.riseSpeed_mps), std(measured.roll_rad), std(measured.pitch_rad)];
assert(all(abs(actual ./ expected - 1) < 0.05), 'measurement noise levels are wrong');
again = shipland.predict.deckMeasurements(motion, t, p, 4);
other = shipland.predict.deckMeasurements(motion, t, p, 5);
assert(isequal(again.height_m, measured.height_m), 'the same seed gave different noise');
correlation = corrcoef(other.height_m, measured.height_m);
assert(abs(correlation(1, 2)) < 0.1, 'different seeds gave correlated noise');
end
