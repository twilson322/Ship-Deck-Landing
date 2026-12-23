function deck = deckMotion(motion, t, p)
%DECKMOTION Ship attitude and landing-spot motion at times t (s).
%   Positions are in a frame that moves with the ship's mean course and speed: x forward, y starboard,
%   z down, origin at the ship's mean center of gravity. With the ship at rest the spot sits at
%   p.ship.landingSpotOffset_m. Yaw, surge and sway are not modeled.
w = motion.encounter_radps;
amplitude = [motion.heave_m, motion.roll_rad, motion.pitch_rad];
series = real(shipland.sea.sumOfSinusoids([amplitude, (1i * w) .* amplitude, (1i * w).^2 .* amplitude], w, t));
heave = series(1, :);   roll = series(2, :);   pitch = series(3, :);
heaveRate = series(4, :);   rollRate = series(5, :);   pitchRate = series(6, :);
heaveAcceleration = series(7, :);   rollAcceleration = series(8, :);   pitchAcceleration = series(9, :);

% Spot = [0; 0; heave] + Ry(pitch) * Rx(roll) * r, differentiated twice.
r = p.ship.landingSpotOffset_m;
cr = cos(roll);   sr = sin(roll);   cp = cos(pitch);   sp = sin(pitch);
lateral = cr * r(2) - sr * r(3);
vertical = sr * r(2) + cr * r(3);
lateralRate = -rollRate .* vertical;
verticalRate = rollRate .* lateral;
lateralAcceleration = -rollAcceleration .* vertical - rollRate.^2 .* lateral;
verticalAcceleration = rollAcceleration .* lateral - rollRate.^2 .* vertical;

deck.time_s = t(:)';
deck.heave_m = heave;
deck.roll_rad = roll;
deck.pitch_rad = pitch;
deck.rollRate_radps = rollRate;
deck.pitchRate_radps = pitchRate;
deck.spotPosition_m = [cp * r(1) + sp .* vertical;
                       lateral;
                       heave - sp * r(1) + cp .* vertical];
deck.spotVelocity_mps = [-sp .* pitchRate * r(1) + cp .* pitchRate .* vertical + sp .* verticalRate;
                         lateralRate;
                         heaveRate - cp .* pitchRate * r(1) - sp .* pitchRate .* vertical + cp .* verticalRate];
deck.spotAcceleration_mps2 = [ ...
    -(cp .* pitchRate.^2 + sp .* pitchAcceleration) * r(1) ...
        + (cp .* pitchAcceleration - sp .* pitchRate.^2) .* vertical + 2 * cp .* pitchRate .* verticalRate + sp .* verticalAcceleration;
    lateralAcceleration;
    heaveAcceleration + (sp .* pitchRate.^2 - cp .* pitchAcceleration) * r(1) ...
        - (cp .* pitchRate.^2 + sp .* pitchAcceleration) .* vertical - 2 * sp .* pitchRate .* verticalRate + cp .* verticalAcceleration];
end
