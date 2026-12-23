function testLandingOnAMovingDeck()
%TESTLANDINGONAMOVINGDECK On a deck that heaves as a sine wave, in still air and with exact
%   knowledge of the deck, following it brings the closing speed near the commanded touchdown speed
%   whatever the deck is doing, and ignoring it does not. A forecast of too much tilt keeps the
%   aircraft from landing.
parameters = shipland.defaultParameters();
parameters.wind.meanSpeed_mps = 0;
parameters.wind.turbulenceIntensity = 0;
parameters.ship.speed_mps = 0.01;
parameters.control.ownPositionError_m = 0;
parameters.control.ownVelocityError_mps = 0;
start_s = 0:1.1:7.7;
data = heavingDeck(parameters, 1.2, 0.8, 100);
strategies = shipland.analysis.landingStrategies();
follow = shipland.aircraft.flyLandings(data, start_s, strategies.follow, parameters, 1);
steady = shipland.aircraft.flyLandings(data, start_s, strategies.steadyDescent, parameters, 1);
commanded = parameters.guidance.touchdownSpeed_mps;
assert(all(follow.landed) && all(abs(follow.closingSpeed_mps - commanded) < 0.35), ...
    'closing speeds %s', mat2str(follow.closingSpeed_mps, 3));
assert(max(steady.closingSpeed_mps) > 1.2, 'a steady descent should meet a rising deck hard');

parameters.guidance.timeLimit_s = 8;
data.forecast(:, :, 2) = deg2rad(9);
waiting = shipland.aircraft.flyLandings(data, start_s, strategies.complete, parameters, 1);
assert(~any(waiting.landed), 'the aircraft landed against its forecast');
end

function data = heavingDeck(parameters, amplitude, frequency, duration)
data.step_s = 0.02;
time = 0:data.step_s:duration;
n = numel(time);
rest = parameters.ship.landingSpotOffset_m;
data.deck.spotPosition_m = rest + [zeros(2, n); amplitude * sin(frequency * time)];
data.deck.spotVelocity_mps = [zeros(2, n); amplitude * frequency * cos(frequency * time)];
data.deck.roll_rad = zeros(1, n);
data.deck.pitch_rad = zeros(1, n);
data.estimate.height = -[amplitude * sin(frequency * time);
    amplitude * frequency * cos(frequency * time)];
data.estimate.lateral = zeros(2, n);
data.estimate.packetAge_s = zeros(1, n);
data.forecast = zeros(parameters.prediction.horizon_s * parameters.prediction.sampleRate_Hz, ...
    duration * parameters.prediction.sampleRate_Hz + 1, 3);
end
