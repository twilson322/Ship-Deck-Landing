function state = seedStream(seed, stream)
%SEEDSTREAM Starting state of the MRG32k3a generator for a whole-number seed and stream.
%   Stream s starts s * 2^127 draws after the generator's standard starting state, and seed k starts k
%   substreams (k * 2^76 draws) into that stream, so no two (seed, stream) pairs overlap in practice.
%   The sea uses stream 0 and sensor noise stream 1. Unlike rand, the numbers depend only on the
%   seed and the stream.
if nargin < 2
    stream = 0;
end
c = shipland.random.constants();
state = c.defaultState;
for k = 1:stream
    state(1:3) = shipland.random.multiplyMatrixMod(c.streamJump1, state(1:3), c.modulus1);
    state(4:6) = shipland.random.multiplyMatrixMod(c.streamJump2, state(4:6), c.modulus2);
end
for k = 1:seed
    state(1:3) = shipland.random.multiplyMatrixMod(c.substreamJump1, state(1:3), c.modulus1);
    state(4:6) = shipland.random.multiplyMatrixMod(c.substreamJump2, state(4:6), c.modulus2);
end
end
