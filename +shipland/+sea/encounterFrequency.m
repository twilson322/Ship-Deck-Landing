function encounter = encounterFrequency(omega, p, heading)
%ENCOUNTERFREQUENCY Frequency (rad/s) at which a ship moving at p.ship.speed_mps meets deep-water waves
%   of frequency omega traveling at heading (rad) from the ship's course, by default the mean wave
%   heading. Head seas raise it, following seas lower it and can make it negative, which means the
%   ship overtakes the wave.
if nargin < 3
    heading = p.ship.waveHeading_rad;
end
waveNumber = omega.^2 / p.environment.gravity_mps2;
encounter = omega - waveNumber .* p.ship.speed_mps .* cos(heading);
end
