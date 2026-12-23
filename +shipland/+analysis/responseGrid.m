function grid = responseGrid(parameters)
%RESPONSEGRID The directional wave spectrum on a grid of frequency and direction, with the ship's
%   response to each cell. grid.energy(i, j) is the wave energy (m^2) of direction grid.angle(i) and
%   frequency grid.omega(j); grid.gains holds each motion's complex response per meter of wave
%   there.
peak = 2 * pi / parameters.sea.peakPeriod_s;
omega = peak * linspace(0.2, 10, 20000);
if isinf(parameters.sea.spreadingExponent)
    angle = 0;
    angleWeight = 1;
else
    angle = linspace(-pi / 2, pi / 2, 91)';
    angleWeight = shipland.sea.directionalSpreading(angle, parameters) * (angle(2) - angle(1));
    angleWeight([1, end]) = angleWeight([1, end]) / 2;
end
frequencyStep = omega(2) - omega(1);
energy = angleWeight * (shipland.sea.jonswapSpectrum(omega, parameters) * frequencyStep);
energy(:, [1, end]) = energy(:, [1, end]) / 2;
rao = shipland.ship.responseOperators(repmat(omega, numel(angle), 1), parameters, ...
    parameters.ship.waveHeading_rad + repmat(angle, 1, numel(omega)));
landingSpotOffset = parameters.ship.landingSpotOffset_m;
spotVertical = rao.heave - landingSpotOffset(1) * rao.pitch + landingSpotOffset(2) * rao.roll;

grid.omega = omega;
grid.angle = angle;
grid.energy = energy;
grid.rao = rao;
grid.gains.waveElevation_m = ones(size(energy));
grid.gains.heave_m = rao.heave;
grid.gains.roll_rad = rao.roll;
grid.gains.pitch_rad = rao.pitch;
grid.gains.spotVertical_m = spotVertical;
grid.gains.spotVerticalVelocity_mps = 1i * rao.encounter_radps .* spotVertical;
grid.gains.spotLateral_m = -landingSpotOffset(3) * rao.roll;
end
