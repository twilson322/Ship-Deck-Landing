function [values, state] = normal(state, count)
%NORMAL Draws count standard normal numbers (Box-Muller) and returns the advanced generator state.
[radius, state] = shipland.random.uniform(state, count);
[angle, state] = shipland.random.uniform(state, count);
values = sqrt(-2 * log(radius)) .* cos(2 * pi * angle);
end
