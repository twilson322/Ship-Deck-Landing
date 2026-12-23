function reference = browserReference(parameters, demo)
%BROWSERREFERENCE Landings in calm air with exact knowledge of the deck, sampled from the page's own
%   deck record, so the page's copy of the aircraft can be compared with this code number for
%   number.
parameters.wind.turbulenceIntensity = 0;
parameters.control.ownPositionError_m = 0;
parameters.control.ownVelocityError_mps = 0;
fine = demo.time_s(1):0.02:demo.time_s(end);
resample = @(values) interp1(demo.time_s(:)', values(:)', fine);
data.step_s = 0.02;
roll = resample(demo.roll_rad);
pitch = resample(demo.pitch_rad);
landingSpotOffset = parameters.ship.landingSpotOffset_m;
data.deck.roll_rad = roll;
data.deck.pitch_rad = pitch;
data.deck.spotPosition_m = [cos(pitch) * landingSpotOffset(1) + ...
    sin(pitch) .* cos(roll) * landingSpotOffset(3);
    -sin(roll) * landingSpotOffset(3);
    resample(demo.heave_m) - sin(pitch) * landingSpotOffset(1) + ...
        cos(pitch) .* cos(roll) * landingSpotOffset(3)];
data.deck.spotVelocity_mps = gradient(data.deck.spotPosition_m, 0.02);
spot = data.deck.spotPosition_m;
rate = data.deck.spotVelocity_mps;
data.estimate.height = [-(spot(3, :) - landingSpotOffset(3)); -rate(3, :)];
data.estimate.lateral = [spot(2, :); rate(2, :)];
data.estimate.packetAge_s = zeros(1, numel(fine));
strategies = shipland.analysis.landingStrategies();
reference.start_s = [5, 40, 90, 200];
reference.steadyDescent = shipland.aircraft.flyLandings(data, reference.start_s, ...
    strategies.steadyDescent, parameters, 1);
reference.followLevel = shipland.aircraft.flyLandings(data, reference.start_s, ...
    strategies.followLevel, parameters, 1);
end
