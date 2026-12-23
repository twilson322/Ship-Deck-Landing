function [rotorCommand_N, integral] = flightControl(state, position_m, velocity_mps, target, integral, p)
%FLIGHTCONTROL Rotor thrust commands that follow target.position_m and target.velocity_mps.
%   position_m and velocity_mps are what the aircraft believes about itself. An outer loop turns their
%   errors into an acceleration, whose sideways part is scaled by target.leanShare, the attitude loop points the thrust along it, and the rate loop and
%   rotor map turn that into thrusts. When a rotor would exceed its range, yaw gives way first and then
%   total thrust, so roll and pitch keep their authority.
c = p.control;
a = p.aircraft;
gravity = p.environment.gravity_mps2;
positionGain = [c.positionGain_radps; c.positionGain_radps; c.heightGain_radps];
velocityGain = [c.velocityGain_radps; c.velocityGain_radps; c.verticalSpeedGain_radps];
wantedVelocity = target.velocity_mps + positionGain .* (target.position_m - position_m);
velocityError = wantedVelocity - velocity_mps;
integral = min(c.integralLimit_mps2, max(-c.integralLimit_mps2, integral + c.integralGain_radps2 * velocityError * c.step_s));
acceleration = velocityGain .* velocityError + integral;
acceleration(3, :) = min(c.maxVerticalAcceleration_mps2, max(-c.maxVerticalAcceleration_mps2, acceleration(3, :)));

up = gravity - acceleration(3, :);
horizontal = target.leanShare .* acceleration(1:2, :);
horizontalSize = sqrt(sum(horizontal.^2, 1));
horizontal = horizontal .* min(1, tan(c.maxTilt_rad) * up ./ max(horizontalSize, 1e-9));
wantedDown = [-horizontal; up];
wantedDown = wantedDown ./ sqrt(sum(wantedDown.^2, 1));

q = state(7:10, :);
omega = state(11:13, :);
rows = bodyAxes(q);
wantedInBody = [sum(rows.x .* wantedDown, 1); sum(rows.y .* wantedDown, 1)];
yaw = atan2(rows.x(2, :), rows.x(1, :));
% The body's down axis moves toward +x with pitch rate and toward -y with roll rate.
wantedRate = c.attitudeGain_radps * [-wantedInBody(2, :); wantedInBody(1, :); -0.3 * yaw];
torque = a.inertia_kgm2 .* (c.rateGain_radps * (wantedRate - omega));
cosTilt = max(0.5, rows.z(3, :));
total = a.mass_kg * up ./ cosTilt;

maxRotor = a.maxThrustToWeight * a.mass_kg * gravity / 4;
unmix = inv(shipland.aircraft.rotorMap(p));
rollPitch = unmix(:, 2:3) * torque(1:2, :);
yawShare = unmix(:, 4) * torque(3, :);
room = min(maxRotor / 2 - abs(rollPitch), [], 1);
yawShare = yawShare .* min(1, max(0, room) ./ max(max(abs(yawShare), [], 1), 1e-9));
rollPitch = rollPitch .* min(1, (maxRotor / 2) ./ max(max(abs(rollPitch), [], 1), 1e-9));
share = rollPitch + yawShare;
perRotor = min(maxRotor - max(share, [], 1), max(-min(share, [], 1), total / 4));
rotorCommand_N = perRotor + share;
end

function rows = bodyAxes(q)
rows.x = [1 - 2 * (q(3, :).^2 + q(4, :).^2); 2 * (q(2, :) .* q(3, :) + q(1, :) .* q(4, :)); 2 * (q(2, :) .* q(4, :) - q(1, :) .* q(3, :))];
rows.y = [2 * (q(2, :) .* q(3, :) - q(1, :) .* q(4, :)); 1 - 2 * (q(2, :).^2 + q(4, :).^2); 2 * (q(3, :) .* q(4, :) + q(1, :) .* q(2, :))];
rows.z = [2 * (q(2, :) .* q(4, :) + q(1, :) .* q(3, :)); 2 * (q(3, :) .* q(4, :) - q(1, :) .* q(2, :)); 1 - 2 * (q(2, :).^2 + q(3, :).^2)];
end
