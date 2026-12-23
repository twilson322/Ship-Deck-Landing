function [values, state] = uniform(state, count)
%UNIFORM Draws count numbers uniformly distributed on (0, 1) and returns the advanced generator
%state.
generator = shipland.random.constants();
values = zeros(count, 1);
for n = 1:count
    first = mod(generator.a12 * state(2) - generator.a13 * state(1), generator.modulus1);
    state(1:3) = [state(2); state(3); first];
    second = mod(generator.a21 * state(6) - generator.a23 * state(4), generator.modulus2);
    state(4:6) = [state(5); state(6); second];
    values(n) = (first - second + generator.modulus1 * (first <= second)) * generator.normalization;
end
end
