function encounter = encounterFrequency(omega, parameters, heading)
%ENCOUNTERFREQUENCY Frequency (rad/s) at which a ship moving at parameters.ship.speed_mps meets
%   deep-water waves of frequency omega traveling at heading (rad) from the ship's course, by
%   default the mean wave heading. Head seas raise it, following seas lower it and can make it
%   negative, which means the ship overtakes the wave.
if nargin < 3
    heading = parameters.ship.waveHeading_rad;
end
waveNumber = omega.^2 / parameters.environment.gravity_mps2;
encounter = omega - waveNumber .* parameters.ship.speed_mps .* cos(heading);
end
