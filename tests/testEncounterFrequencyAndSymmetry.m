function testEncounterFrequencyAndSymmetry()
%Encounter frequency follows the deep-water formula for head, beam and following seas, and is negative
%for waves the ship overtakes; head seas cause no roll and beam seas no pitch.
p = shipland.defaultParameters();
g = p.environment.gravity_mps2;
U = p.ship.speed_mps;
omega = linspace(0.3, 3, 50)';

p.ship.waveHeading_rad = pi;
assert(max(abs(shipland.sea.encounterFrequency(omega, p) - (omega + omega.^2 * U / g))) < 1e-12, 'head-seas encounter frequency is wrong');
rao = shipland.ship.responseOperators(omega, p);
assert(max(abs(rao.roll)) < 1e-12 && max(abs(rao.pitch)) > 1e-3, 'head seas should pitch the ship and not roll it');

p.ship.waveHeading_rad = pi / 2;
assert(max(abs(shipland.sea.encounterFrequency(omega, p) - omega)) < 1e-12, 'beam-seas encounter frequency should equal the wave frequency');
rao = shipland.ship.responseOperators(omega, p);
assert(max(abs(rao.pitch)) < 1e-12 && max(abs(rao.roll)) > 1e-3, 'beam seas should roll the ship and not pitch it');

p.ship.waveHeading_rad = 0;
p.ship.speed_mps = 0;
assert(max(abs(shipland.sea.encounterFrequency(omega, p) - omega)) < 1e-12, 'a stopped ship should meet waves at their own frequency');

p.ship.speed_mps = U;
overtaken = omega > g / U;
assert(any(overtaken) && all(shipland.sea.encounterFrequency(omega(overtaken), p) < 0), ...
    'waves slower than the ship should meet it at a negative encounter frequency');
end
