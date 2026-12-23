function rate = derivative(state, rotorCommand_N, wind_mps, heightAboveDeck_m, parameters)
%DERIVATIVE Rigid-body quadrotor dynamics for many aircraft at once, one per column.
%   state rows: 1:3 position (m) and 4:6 velocity (m/s) in the ship's steady frame (x forward,
%   y starboard, z down), 7:10 attitude quaternion (scalar first, body to steady frame), 11:13 body
%   rates (rad/s), 14:17 rotor thrusts (N). wind_mps is the air's velocity in the same frame.
%   Near the deck each rotor gains thrust by the Cheeseman-Bennett ground-effect factor.
aircraft = parameters.aircraft;
velocity = state(4:6, :);
attitude = state(7:10, :);
omega = state(11:13, :);
rotorHeight = max(heightAboveDeck_m, 0.5 * aircraft.rotorRadius_m);
thrust = state(14:17, :) .* (1 ./ (1 - (aircraft.rotorRadius_m ./ (4 * rotorHeight)).^2));

total = sum(thrust, 1);
bodyDown = [2 * (attitude(2, :) .* attitude(4, :) + attitude(1, :) .* attitude(3, :));
    2 * (attitude(3, :) .* attitude(4, :) - attitude(1, :) .* attitude(2, :));
    1 - 2 * (attitude(2, :).^2 + attitude(3, :).^2)];
airVelocity = wind_mps - velocity;
drag = 0.5 * parameters.wind.airDensity_kgpm3 * aircraft.dragArea_m2 * ...
    sqrt(sum(airVelocity.^2, 1)) .* airVelocity;
acceleration = (drag - total .* bodyDown) / aircraft.mass_kg;
acceleration(3, :) = acceleration(3, :) + parameters.environment.gravity_mps2;

torque = shipland.aircraft.rotorMap(parameters) * thrust;
torque = torque(2:4, :);
inertia = aircraft.inertia_kgm2;
gyroscopic = [(inertia(3) - inertia(2)) * omega(2, :) .* omega(3, :);
    (inertia(1) - inertia(3)) * omega(3, :) .* omega(1, :);
    (inertia(2) - inertia(1)) * omega(1, :) .* omega(2, :)];
angularAcceleration = (torque - gyroscopic) ./ inertia;
quaternionRate = 0.5 * [ ...
    -attitude(2, :) .* omega(1, :) - attitude(3, :) .* omega(2, :) - ...
        attitude(4, :) .* omega(3, :); ...
     attitude(1, :) .* omega(1, :) + attitude(3, :) .* omega(3, :) - ...
         attitude(4, :) .* omega(2, :); ...
     attitude(1, :) .* omega(2, :) + attitude(4, :) .* omega(1, :) - ...
         attitude(2, :) .* omega(3, :); ...
     attitude(1, :) .* omega(3, :) + attitude(2, :) .* omega(2, :) - attitude(3, :) .* omega(1, :)];
rate = [velocity;
    acceleration;
    quaternionRate;
    angularAcceleration;
    (rotorCommand_N - state(14:17, :)) / aircraft.rotorLag_s];
end
