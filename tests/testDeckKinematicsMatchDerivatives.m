function testDeckKinematicsMatchDerivatives()
%Landing-spot velocity and acceleration equal the time derivatives of its position, the spot keeps
%its distance from the center of gravity, and a calm sea leaves the spot at its offset.
p = shipland.defaultParameters();
p.sea.frequencySlices = 100;
p.sea.directionsPerSlice = 3;
p.ship.landingSpotOffset_m = [-50; 4; -8];
motion = shipland.ship.shipMotion(shipland.sea.synthesizeSea(p), p);
step = 1e-4;
times = 37 + 61 * (0:5);
for t = times
    deck = shipland.ship.deckMotion(motion, [t - step, t, t + step], p);
    velocity = (deck.spotPosition_m(:, 3) - deck.spotPosition_m(:, 1)) / (2 * step);
    acceleration = (deck.spotVelocity_mps(:, 3) - deck.spotVelocity_mps(:, 1)) / (2 * step);
    assert(norm(velocity - deck.spotVelocity_mps(:, 2)) < 1e-6 * max(1, norm(velocity)), 'spot velocity is not the derivative of position at t = %g s', t);
    assert(norm(acceleration - deck.spotAcceleration_mps2(:, 2)) < 1e-6 * max(1, norm(acceleration)), 'spot acceleration is not the derivative of velocity at t = %g s', t);
end

deck = shipland.ship.deckMotion(motion, 0:0.5:600, p);
leverArm = deck.spotPosition_m - [zeros(2, numel(deck.time_s)); deck.heave_m];
assert(max(abs(sqrt(sum(leverArm.^2)) - norm(p.ship.landingSpotOffset_m))) < 1e-9, 'the spot moved relative to the hull');

calm = motion;
calm.heave_m(:) = 0;
calm.roll_rad(:) = 0;
calm.pitch_rad(:) = 0;
deck = shipland.ship.deckMotion(calm, 0:10:100, p);
assert(max(max(abs(deck.spotPosition_m - p.ship.landingSpotOffset_m))) < 1e-12, 'in a calm sea the spot left its offset');
end
