function deck = deckMotion(motion, time, parameters)
%DECKMOTION Ship attitude and landing-spot motion at times t (s). Positions are in a frame that
%   moves with the ship's mean course and speed: x forward, y starboard, z down, origin at the
%   ship's mean center of gravity. With the ship at rest the spot sits at
%   parameters.ship.landingSpotOffset_m. Yaw, surge and sway are not modeled.
encounter = motion.encounter_radps;
amplitude = [motion.heave_m, motion.roll_rad, motion.pitch_rad];
series = real(shipland.sea.sumOfSinusoids([amplitude, (1i * encounter) .* amplitude, ...
    (1i * encounter).^2 .* amplitude], encounter, time));
heave = series(1, :);
roll = series(2, :);
pitch = series(3, :);
heaveRate = series(4, :);
rollRate = series(5, :);
pitchRate = series(6, :);
heaveAcceleration = series(7, :);
rollAcceleration = series(8, :);
pitchAcceleration = series(9, :);

% Spot = [0; 0; heave] + Ry(pitch) * Rx(roll) * r, differentiated twice.
landingSpotOffset = parameters.ship.landingSpotOffset_m;
cosRoll = cos(roll);
sinRoll = sin(roll);
cosPitch = cos(pitch);
sinPitch = sin(pitch);
lateral = cosRoll * landingSpotOffset(2) - sinRoll * landingSpotOffset(3);
vertical = sinRoll * landingSpotOffset(2) + cosRoll * landingSpotOffset(3);
lateralRate = -rollRate .* vertical;
verticalRate = rollRate .* lateral;
lateralAcceleration = -rollAcceleration .* vertical - rollRate.^2 .* lateral;
verticalAcceleration = rollAcceleration .* lateral - rollRate.^2 .* vertical;

deck.time_s = time(:)';
deck.heave_m = heave;
deck.roll_rad = roll;
deck.pitch_rad = pitch;
deck.rollRate_radps = rollRate;
deck.pitchRate_radps = pitchRate;
deck.spotPosition_m = [cosPitch * landingSpotOffset(1) + sinPitch .* vertical;
                       lateral;
                       heave - sinPitch * landingSpotOffset(1) + cosPitch .* vertical];
deck.spotVelocity_mps = [-sinPitch .* pitchRate * landingSpotOffset(1) + ...
    cosPitch .* pitchRate .* vertical + sinPitch .* verticalRate;
                         lateralRate;
                         heaveRate - cosPitch .* pitchRate * landingSpotOffset(1) - ...
                             sinPitch .* pitchRate .* vertical + cosPitch .* verticalRate];
deck.spotAcceleration_mps2 = [ ...
    -(cosPitch .* pitchRate.^2 + sinPitch .* pitchAcceleration) * landingSpotOffset(1) ...
        + (cosPitch .* pitchAcceleration - sinPitch .* pitchRate.^2) .* vertical + ...
            2 * cosPitch .* pitchRate .* verticalRate + sinPitch .* verticalAcceleration;
    lateralAcceleration;
    heaveAcceleration + (sinPitch .* pitchRate.^2 - cosPitch .* pitchAcceleration) * ...
        landingSpotOffset(1) ...
        - (cosPitch .* pitchRate.^2 + sinPitch .* pitchAcceleration) .* vertical - ...
            2 * sinPitch .* pitchRate .* verticalRate + cosPitch .* verticalAcceleration];
end
