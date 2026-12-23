function [values, state] = uniform(state, count)
%UNIFORM Draws count numbers uniformly distributed on (0, 1) and returns the advanced generator state.
c = shipland.random.constants();
values = zeros(count, 1);
for n = 1:count
    first = mod(c.a12 * state(2) - c.a13 * state(1), c.modulus1);
    state(1:3) = [state(2); state(3); first];
    second = mod(c.a21 * state(6) - c.a23 * state(4), c.modulus2);
    state(4:6) = [state(5); state(6); second];
    values(n) = (first - second + c.modulus1 * (first <= second)) * c.normalization;
end
end
