function testEncounterFrequencyAndSymmetry()
%Encounter frequency follows the deep-water formula for head, beam and following seas, and is
%negative for waves the ship overtakes; head seas cause no roll and beam seas no pitch.
parameters = shipland.defaultParameters();
gravity = parameters.environment.gravity_mps2;
speed = parameters.ship.speed_mps;
omega = linspace(0.3, 3, 50)';

parameters.ship.waveHeading_rad = pi;
assert(max(abs(shipland.sea.encounterFrequency(omega, parameters) - ...
    (omega + omega.^2 * speed / gravity))) < 1e-12, 'head-seas encounter frequency is wrong');
rao = shipland.ship.responseOperators(omega, parameters);
assert(max(abs(rao.roll)) < 1e-12 && max(abs(rao.pitch)) > 1e-3, ...
    'head seas should pitch the ship and not roll it');

parameters.ship.waveHeading_rad = pi / 2;
assert(max(abs(shipland.sea.encounterFrequency(omega, parameters) - omega)) < 1e-12, ...
    'beam-seas encounter frequency should equal the wave frequency');
rao = shipland.ship.responseOperators(omega, parameters);
assert(max(abs(rao.pitch)) < 1e-12 && max(abs(rao.roll)) > 1e-3, ...
    'beam seas should roll the ship and not pitch it');

parameters.ship.waveHeading_rad = 0;
parameters.ship.speed_mps = 0;
assert(max(abs(shipland.sea.encounterFrequency(omega, parameters) - omega)) < 1e-12, ...
    'a stopped ship should meet waves at their own frequency');

parameters.ship.speed_mps = speed;
overtaken = omega > gravity / speed;
assert(any(overtaken) && all(shipland.sea.encounterFrequency(omega(overtaken), parameters) < 0), ...
    'waves slower than the ship should meet it at a negative encounter frequency');
end
