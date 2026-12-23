function measured = deckMeasurements(motion, time, parameters, seed)
%DECKMEASUREMENTS What the ship's motion sensors report at times t: the landing spot's height above
%   its rest position (m, up positive), its upward speed (m/s), and the ship's roll and pitch (rad),
%   each with white measurement noise of the size set in parameters.prediction. seed selects the
%   noise.
deck = shipland.ship.deckMotion(motion, time, parameters);
measured.height_m = -(deck.spotPosition_m(3, :)' - parameters.ship.landingSpotOffset_m(3));
measured.riseSpeed_mps = -deck.spotVelocity_mps(3, :)';
measured.roll_rad = deck.roll_rad';
measured.pitch_rad = deck.pitch_rad';

% Noise comes from its own random stream, so it never reuses the sea's numbers.
noiseStream = 1;
[noise, ~] = shipland.random.normal(shipland.random.seedStream(seed, noiseStream), 4 * numel(time));
noise = reshape(noise, [], 4);
measured.height_m = measured.height_m + parameters.prediction.heightNoise_m * noise(:, 1);
measured.riseSpeed_mps = measured.riseSpeed_mps + ...
    parameters.prediction.speedNoise_mps * noise(:, 2);
measured.roll_rad = measured.roll_rad + parameters.prediction.attitudeNoise_rad * noise(:, 3);
measured.pitch_rad = measured.pitch_rad + parameters.prediction.attitudeNoise_rad * noise(:, 4);
end
