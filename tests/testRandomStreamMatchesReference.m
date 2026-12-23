function testRandomStreamMatchesReference()
%The generator reproduces L'Ecuyer's published MRG32k3a outputs, its substream and stream jump
%matrices equal the transition matrices raised to 2^76 and 2^127, and seeds give different,
%reproducible streams.
generator = shipland.random.constants();
[values, ~] = shipland.random.uniform(generator.defaultState, 3);
assert(max(abs(values - [0.127011122046577; 0.318527565396795; 0.309186015583270])) < 1e-14, ...
    'first outputs differ from the published MRG32k3a sequence');

transition1 = [0, 1, 0; 0, 0, 1; generator.modulus1 - generator.a13, generator.a12, 0];
transition2 = [0, 1, 0; 0, 0, 1; generator.modulus2 - generator.a23, 0, generator.a21];
for squaring = 1:127
    transition1 = shipland.random.multiplyMatrixMod(transition1, transition1, generator.modulus1);
    transition2 = shipland.random.multiplyMatrixMod(transition2, transition2, generator.modulus2);
    if squaring == 76
        assert(isequal(transition1, generator.substreamJump1) && ...
            isequal(transition2, generator.substreamJump2), 'substream jump matrices are wrong');
    end
end
assert(isequal(transition1, generator.streamJump1) && ...
    isequal(transition2, generator.streamJump2), 'stream jump matrices are wrong');

assert(isequal(shipland.random.seedStream(0), generator.defaultState), ...
    'seed 0 should be the standard starting state');
[first, ~] = shipland.random.uniform(shipland.random.seedStream(7), 1000);
[again, ~] = shipland.random.uniform(shipland.random.seedStream(7), 1000);
[other, ~] = shipland.random.uniform(shipland.random.seedStream(8), 1000);
assert(isequal(first, again), 'the same seed gave different numbers');
correlation = corrcoef(first, other);
assert(abs(correlation(1, 2)) < 0.1, 'neighboring seeds give correlated streams');
assert(all(first > 0 & first < 1) && abs(mean(first) - 0.5) < 0.03, ...
    'draws are not uniform on (0, 1)');
end
