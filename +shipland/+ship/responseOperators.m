function rao = responseOperators(omega, parameters, heading)
%RESPONSEOPERATORS Ship heave (m), roll (rad) and pitch (rad) per meter of wave amplitude, as
%   complex gains, for waves of frequency omega (rad/s) traveling at heading (rad) from the ship's
%   course, by default the mean wave heading. heading is a scalar or the same size as omega. The
%   hull is a box of the ship's length and beam. It is pushed toward the average height and average
%   slope of the water under it, and responds through a second-order system in each axis. Waves much
%   shorter than the ship average out and barely move it; very long waves carry it with the surface.
%   The response is evaluated at the encounter frequency, which is negative when the ship overtakes
%   the waves; H(-jw) = conj(H(jw)) keeps the result a real motion.
if nargin < 3
    heading = parameters.ship.waveHeading_rad;
end
ship = parameters.ship;
waveNumber = omega.^2 / parameters.environment.gravity_mps2;
alongShip = waveNumber .* cos(heading);
acrossShip = waveNumber .* sin(heading);
halfLength = alongShip * ship.length_m / 2;
halfBeam = acrossShip * ship.beam_m / 2;

meanHeight = meanOverHull(halfLength) .* meanOverHull(halfBeam);
slopeForward = -1i * alongShip .* slopeOverHull(halfLength) .* meanOverHull(halfBeam);
slopeStarboard = -1i * acrossShip .* slopeOverHull(halfBeam) .* meanOverHull(halfLength);

% The position the water alone would put the hull in. z is down, so the hull rises with the water;
% the bow rises on a surface that climbs forward; the ship rolls to port (negative) on a surface
% that climbs to starboard.
rao.heaveForcing = -meanHeight;
rao.rollForcing = -slopeStarboard;
rao.pitchForcing = slopeForward;

rao.encounter_radps = shipland.sea.encounterFrequency(omega, parameters, heading);
encounter_radps = rao.encounter_radps;
rao.heave = rao.heaveForcing .* secondOrder(encounter_radps, ship.heaveNaturalFrequency_radps, ...
    ship.heaveDampingRatio);
rao.roll = rao.rollForcing .* secondOrder(encounter_radps, ship.rollNaturalFrequency_radps, ...
    ship.rollDampingRatio);
rao.pitch = rao.pitchForcing .* secondOrder(encounter_radps, ship.pitchNaturalFrequency_radps, ...
    ship.pitchDampingRatio);
end

function factor = meanOverHull(halfPhase)
% Average of cos(kx + phase) over the hull, relative to its value at the center: sin(u)/u.
factor = ones(size(halfPhase));
nonzero = halfPhase ~= 0;
factor(nonzero) = sin(halfPhase(nonzero)) ./ halfPhase(nonzero);
end

function factor = slopeOverHull(halfPhase)
% Least-squares slope of the surface over the hull, relative to the slope at the center:
% 3 (sin u - u cos u) / u^3. The series avoids cancellation near u = 0.
u = halfPhase;
factor = 1 - u.^2 / 10 + u.^4 / 280;
large = abs(u) > 1e-2;
factor(large) = 3 * (sin(u(large)) - u(large) .* cos(u(large))) ./ u(large).^3;
end

function gain = secondOrder(omega, naturalFrequency, dampingRatio)
gain = naturalFrequency^2 ./ ...
    (naturalFrequency^2 - omega.^2 + 2i * dampingRatio * naturalFrequency * omega);
end
