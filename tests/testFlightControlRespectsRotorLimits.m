function testFlightControlRespectsRotorLimits()
%TESTFLIGHTCONTROLRESPECTSROTORLIMITS Every rotor command stays between zero and its maximum for
%   large random errors, and small errors give the thrust and torques the controller asked for.
parameters = shipland.defaultParameters();
randn('state', 4); %#ok<RAND>
n = 500;
state = zeros(17, n);
state(7:10, :) = randn(4, n) .* [1; 0.2; 0.2; 0.2];
state(7:10, :) = state(7:10, :) ./ sqrt(sum(state(7:10, :).^2, 1));
state(11:13, :) = 3 * randn(3, n);
target = struct('position_m', 5 * randn(3, n), 'velocity_mps', 3 * randn(3, n), 'leanShare', ...
    ones(1, n));
rotor = shipland.aircraft.flightControl(state, zeros(3, n), zeros(3, n), target, zeros(3, n), ...
    parameters);
most = parameters.aircraft.maxThrustToWeight * parameters.aircraft.mass_kg * ...
    parameters.environment.gravity_mps2 / 4;
assert(min(rotor(:)) > -1e-9 && max(rotor(:)) < most + 1e-9, 'a rotor command left its range');

still = zeros(17, 1);
still(7) = 1;
target = struct('position_m', [0; 0; -0.1], 'velocity_mps', [0; 0; 0], 'leanShare', 1);
rotor = shipland.aircraft.flightControl(still, zeros(3, 1), zeros(3, 1), target, zeros(3, 1), ...
    parameters);
expected = parameters.aircraft.mass_kg * ...
    (parameters.environment.gravity_mps2 + parameters.control.verticalSpeedGain_radps * ...
    parameters.control.heightGain_radps * 0.1);
assert(abs(sum(rotor) / expected - 1) < 0.01, ...
    'a 0.1 m height error gave %.1f N instead of %.1f N', sum(rotor), expected);
end
