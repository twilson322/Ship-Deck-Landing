function testLandingOnAMovingDeck()
%TESTLANDINGONAMOVINGDECK On a deck that heaves as a sine wave, in still air and with exact knowledge of
%   the deck, following it brings the closing speed near the commanded touchdown speed whatever the deck
%   is doing, and ignoring it does not. A forecast of too much tilt keeps the aircraft from landing.
p = shipland.defaultParameters();
p.wind.meanSpeed_mps = 0;
p.wind.turbulenceIntensity = 0;
p.ship.speed_mps = 0.01;
p.control.ownPositionError_m = 0;
p.control.ownVelocityError_mps = 0;
start_s = 0:1.1:7.7;
data = heavingDeck(p, 1.2, 0.8, 100);
strategies = shipland.analysis.landingStrategies();
follow = shipland.aircraft.flyLandings(data, start_s, strategies.follow, p, 1);
steady = shipland.aircraft.flyLandings(data, start_s, strategies.steadyDescent, p, 1);
commanded = p.guidance.touchdownSpeed_mps;
assert(all(follow.landed) && all(abs(follow.closingSpeed_mps - commanded) < 0.35), 'closing speeds %s', mat2str(follow.closingSpeed_mps, 3));
assert(max(steady.closingSpeed_mps) > 1.2, 'a steady descent should meet a rising deck hard');

p.guidance.timeLimit_s = 8;
data.forecast(:, :, 2) = deg2rad(9);
waiting = shipland.aircraft.flyLandings(data, start_s, strategies.complete, p, 1);
assert(~any(waiting.landed), 'the aircraft landed against its forecast');
end

function data = heavingDeck(p, amplitude, frequency, duration)
data.step_s = 0.02;
t = 0:data.step_s:duration;
n = numel(t);
rest = p.ship.landingSpotOffset_m;
data.deck.spotPosition_m = rest + [zeros(2, n); amplitude * sin(frequency * t)];
data.deck.spotVelocity_mps = [zeros(2, n); amplitude * frequency * cos(frequency * t)];
data.deck.roll_rad = zeros(1, n);
data.deck.pitch_rad = zeros(1, n);
data.estimate.height = -[amplitude * sin(frequency * t); amplitude * frequency * cos(frequency * t)];
data.estimate.lateral = zeros(2, n);
data.estimate.packetAge_s = zeros(1, n);
data.forecast = zeros(p.prediction.horizon_s * p.prediction.sampleRate_Hz, duration * p.prediction.sampleRate_Hz + 1, 3);
end
