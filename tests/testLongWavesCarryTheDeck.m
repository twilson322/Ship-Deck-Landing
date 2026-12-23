function testLongWavesCarryTheDeck()
%In a very long wave the ship rides the surface, so the landing spot rises and falls with the water
%directly under it. Head seas check the sign and lever arm of pitch; beam seas, with the spot moved
%to starboard, check those of roll.
parameters = shipland.defaultParameters();
parameters.ship.speed_mps = 0;
parameters.ship.landingSpotOffset_m = [-50; 6; -8];
sea.frequency_radps = 0.01;
sea.wavenumber_radpm = sea.frequency_radps^2 / parameters.environment.gravity_mps2;
sea.amplitude_m = 1;
sea.phase_rad = 0.3;
sea.directionOffset_rad = 0;
time = linspace(0, 2 * pi / sea.frequency_radps, 400);
landingSpotOffset = parameters.ship.landingSpotOffset_m;

for heading = [pi, pi / 2]
    parameters.ship.waveHeading_rad = heading;
    deck = shipland.ship.deckMotion(shipland.ship.shipMotion(sea, parameters), time, parameters);
    waveDirection = [cos(heading); sin(heading)];
    surfaceAt = @(x, y) sea.amplitude_m * ...
        cos(sea.frequency_radps * time - sea.wavenumber_radpm * ...
        (x * waveDirection(1) + y * waveDirection(2)) + sea.phase_rad);
    % Compare differences between the spot and the center of gravity, so the check isolates the
    % rotation: across 50 m of a 600 km wave the surface height differs by under a millimeter, far
    % less than the heave.
    deckRise = -((deck.spotPosition_m(3, :) - landingSpotOffset(3)) - deck.heave_m);
    waterRise = surfaceAt(landingSpotOffset(1), landingSpotOffset(2)) - surfaceAt(0, 0);
    assert(max(abs(deckRise - waterRise)) < 0.02 * max(abs(waterRise)), ...
        'at heading %.0f deg the spot does not follow the water under it', rad2deg(heading));
end
end
