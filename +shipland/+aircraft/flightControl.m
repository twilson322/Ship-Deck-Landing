function [rotorCommand_N, integral] = flightControl(state, position_m, velocity_mps, target, ...
    integral, parameters)
%FLIGHTCONTROL Rotor thrust commands that follow target.position_m and target.velocity_mps.
%   position_m and velocity_mps are what the aircraft believes about itself. An outer loop turns
%   their errors into an acceleration, whose sideways part is scaled by target.leanShare, the
%   attitude loop points the thrust along it, and the rate loop and rotor map turn that into
%   thrusts. When a rotor would exceed its range, yaw gives way first and then total thrust, so roll
%   and pitch keep their authority.
control = parameters.control;
aircraft = parameters.aircraft;
gravity = parameters.environment.gravity_mps2;
positionGain = [control.positionGain_radps; control.positionGain_radps; control.heightGain_radps];
velocityGain = [control.velocityGain_radps;
    control.velocityGain_radps;
    control.verticalSpeedGain_radps];
wantedVelocity = target.velocity_mps + positionGain .* (target.position_m - position_m);
velocityError = wantedVelocity - velocity_mps;
integral = min(control.integralLimit_mps2, ...
    max(-control.integralLimit_mps2, integral + control.integralGain_radps2 * velocityError * ...
    control.step_s));
acceleration = velocityGain .* velocityError + integral;
acceleration(3, :) = min(control.maxVerticalAcceleration_mps2, ...
    max(-control.maxVerticalAcceleration_mps2, acceleration(3, :)));

wantedUp = gravity - acceleration(3, :);
horizontal = target.leanShare .* acceleration(1:2, :);
horizontalSize = sqrt(sum(horizontal.^2, 1));
horizontal = horizontal .* min(1, tan(control.maxTilt_rad) * wantedUp ./ max(horizontalSize, 1e-9));
wantedDown = [-horizontal; wantedUp];
wantedDown = wantedDown ./ sqrt(sum(wantedDown.^2, 1));

attitude = state(7:10, :);
omega = state(11:13, :);
rows = bodyAxes(attitude);
wantedInBody = [sum(rows.x .* wantedDown, 1); sum(rows.y .* wantedDown, 1)];
yaw = atan2(rows.x(2, :), rows.x(1, :));
% The body's down axis moves toward +x with pitch rate and toward -y with roll rate.
wantedRate = control.attitudeGain_radps * [-wantedInBody(2, :); wantedInBody(1, :); -0.3 * yaw];
torque = aircraft.inertia_kgm2 .* (control.rateGain_radps * (wantedRate - omega));
cosTilt = max(0.5, rows.z(3, :));
total = aircraft.mass_kg * wantedUp ./ cosTilt;

maxRotor = aircraft.maxThrustToWeight * aircraft.mass_kg * gravity / 4;
unmix = inv(shipland.aircraft.rotorMap(parameters));
rollPitch = unmix(:, 2:3) * torque(1:2, :);
yawShare = unmix(:, 4) * torque(3, :);
room = min(maxRotor / 2 - abs(rollPitch), [], 1);
yawShare = yawShare .* min(1, max(0, room) ./ max(max(abs(yawShare), [], 1), 1e-9));
rollPitch = rollPitch .* min(1, (maxRotor / 2) ./ max(max(abs(rollPitch), [], 1), 1e-9));
share = rollPitch + yawShare;
perRotor = min(maxRotor - max(share, [], 1), max(-min(share, [], 1), total / 4));
rotorCommand_N = perRotor + share;
end

function rows = bodyAxes(attitude)
rows.x = [1 - 2 * (attitude(3, :).^2 + attitude(4, :).^2);
    2 * (attitude(2, :) .* attitude(3, :) + attitude(1, :) .* attitude(4, :));
    2 * (attitude(2, :) .* attitude(4, :) - attitude(1, :) .* attitude(3, :))];
rows.y = [2 * (attitude(2, :) .* attitude(3, :) - attitude(1, :) .* attitude(4, :));
    1 - 2 * (attitude(2, :).^2 + attitude(4, :).^2);
    2 * (attitude(3, :) .* attitude(4, :) + attitude(1, :) .* attitude(2, :))];
rows.z = [2 * (attitude(2, :) .* attitude(4, :) + attitude(1, :) .* attitude(3, :));
    2 * (attitude(3, :) .* attitude(4, :) - attitude(1, :) .* attitude(2, :));
    1 - 2 * (attitude(2, :).^2 + attitude(3, :).^2)];
end
