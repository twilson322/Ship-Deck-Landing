function result = flyLandings(data, start_s, strategy, parameters, seed, recordColumn)
%FLYLANDINGS Flies one landing per entry of start_s in the sea that data describes.
%   strategy.followDeck descend relative to the moving deck instead of its average height
%   strategy.predict commit only when the forecast allows it, and abort when it stops allowing it
%   strategy.levelOut stop leaning into the wind just above the deck, so the skids meet it flat
%   recordColumn (optional) keeps the full history of that landing. Each aircraft starts in a steady
%   hover parameters.guidance.hoverAbove_m above the deck's average height. A flight ends when the
%   skids touch the deck or at parameters.guidance.timeLimit_s, which counts as not landed.
if nargin < 6
    recordColumn = 0;
end
guidance = parameters.guidance;
control = parameters.control;
n = numel(start_s);
start_s = start_s(:)';
gravity = parameters.environment.gravity_mps2;
rest = parameters.ship.landingSpotOffset_m;
skid = parameters.aircraft.skidHeight_m;

windStream = 4;
steps = round(guidance.timeLimit_s / control.step_s);
randomState = shipland.random.seedStream(seed, windStream);
[draws, randomState] = shipland.random.normal(randomState, 9 * n);
draws = reshape(draws, 9, n);
meanWind = parameters.wind.meanSpeed_mps * [cos(parameters.ship.waveHeading_rad);
    sin(parameters.ship.waveHeading_rad);
    0] - [parameters.ship.speed_mps;
    0;
    0];
airspeed = norm(meanWind);
gustSd = parameters.wind.turbulenceIntensity * parameters.wind.meanSpeed_mps * [1; 1; 0.5];
gustTime = [parameters.wind.lengthHorizontal_m;
    parameters.wind.lengthHorizontal_m;
    parameters.wind.lengthVertical_m] / airspeed;
gust = draws(1:3, :);
ownError = draws(4:9, :);
ownSd = [control.ownPositionError_m * ones(3, 1); control.ownVelocityError_mps * ones(3, 1)];

state = zeros(17, n);
state(1:3, :) = repmat(rest + [0; 0; -guidance.hoverAbove_m - skid], 1, n);
state(14:17, :) = parameters.aircraft.mass_kg * gravity / 4;
dragForce = 0.5 * parameters.wind.airDensity_kgpm3 * parameters.aircraft.dragArea_m2 * ...
    airspeed * meanWind;
integral = repmat(-dragForce / parameters.aircraft.mass_kg, 1, n);
tilt = atan2(norm(dragForce), parameters.aircraft.mass_kg * gravity);
axis = [-dragForce(2); dragForce(1)] / norm(dragForce);
state(7:9, :) = repmat([cos(tilt / 2); sin(tilt / 2) * axis], 1, n);

descending = false(1, n);
if ~strategy.predict
    descending(:) = true;
end
blend = zeros(1, n);
commandedHeight = guidance.hoverAbove_m * ones(1, n);
committedAt = nan(1, n);
aborts = zeros(1, n);
active = true(1, n);
result.landed = false(1, n);
[result.duration_s, result.closingSpeed_mps, result.offset_m, result.slidingSpeed_mps, ...
    result.tilt_rad] = deal(nan(1, n));
history = [];

for k = 1:steps
    now = (k - 1) * control.step_s;
    tick = min(size(data.deck.spotPosition_m, 2), floor((start_s + now) / data.step_s + 1e-6) + 1);
    fraction = (start_s + now) / data.step_s - (tick - 1);
    next = min(size(data.deck.spotPosition_m, 2), tick + 1);
    spot = data.deck.spotPosition_m(:, tick) .* (1 - fraction) + ...
        data.deck.spotPosition_m(:, next) .* fraction;
    spotVelocity = data.deck.spotVelocity_mps(:, tick) .* (1 - fraction) + ...
        data.deck.spotVelocity_mps(:, next) .* fraction;
    roll = data.deck.roll_rad(tick);
    pitch = data.deck.pitch_rad(tick);
    deckDown = [sin(pitch) .* cos(roll); -sin(roll); cos(pitch) .* cos(roll)];
    fromSpot = state(1:3, :) - spot;
    height = -sum(fromSpot .* deckDown, 1) - skid;

    touching = active & height <= 0;
    if any(touching)
        relative = state(4:6, :) - spotVelocity;
        closing = sum(relative .* deckDown, 1);
        sliding = relative - closing .* deckDown;
        bodyDown = downAxis(state(7:10, :));
        inPlane = fromSpot + (height + skid) .* deckDown;
        result.landed(touching) = true;
        result.duration_s(touching) = now;
        result.closingSpeed_mps(touching) = closing(touching);
        result.offset_m(touching) = sqrt(sum(inPlane(:, touching).^2, 1));
        result.slidingSpeed_mps(touching) = sqrt(sum(sliding(:, touching).^2, 1));
        result.tilt_rad(touching) = acos(min(1, ...
            sum(bodyDown(:, touching) .* deckDown(:, touching), 1)));
        active(touching) = false;
    end
    if ~any(active)
        break
    end

    if mod(k - 1, round(data.step_s / control.step_s)) == 0
        deckHeight = data.estimate.height(:, tick);
        deckLateral = data.estimate.lateral(:, tick);
        packetAge = data.estimate.packetAge_s(tick);
    end
    own = state(1:6, :) + ownSd .* ownError;
    % Everything below uses only what the aircraft measures and the ship has sent.
    knownHeight = -(own(3, :) - rest(3)) - skid - strategy.followDeck * deckHeight(1, :);
    positionError = sqrt(sum((own(1:2, :) - rest(1:2) - [zeros(1, n);
        strategy.followDeck * deckLateral(1, :)]).^2, 1));

    if strategy.predict && ...
        mod(k - 1, round(parameters.prediction.decisionSpacing_s / control.step_s)) == 0
        timeLeft = descentTime(max(knownHeight, 0), guidance);
        allowed = landingAllowed(data, start_s + now, timeLeft, strategy, parameters) & ...
            packetAge <= guidance.abortPacketAge_s;
        begin = active & ~descending & allowed & ...
            positionError < guidance.abortPositionError_m / 2 & ...
            knownHeight > guidance.hoverAbove_m / 2;
        committedAt(begin) = now;
        giveUp = active & descending & knownHeight > guidance.commitHeight_m & ...
            (~allowed | positionError > guidance.abortPositionError_m);
        aborts(giveUp) = aborts(giveUp) + 1;
        descending = (descending | begin) & ~giveUp;
    end

    % Hovering aircraft hold still. Descending ones blend into moving with the deck over about a
    % second.
    blend = blend + (descending - blend) * control.step_s / 0.5;
    follow = strategy.followDeck * blend;
    closingSpeed = min(guidance.descentSpeed_mps, ...
        max(guidance.touchdownSpeed_mps, guidance.descentSpeed_mps * commandedHeight / ...
        guidance.flareHeight_m));
    climbSpeed = min(guidance.descentSpeed_mps, 1.0 * (guidance.hoverAbove_m - commandedHeight));
    heightRate = -closingSpeed .* descending + climbSpeed .* ~descending;
    commandedHeight = commandedHeight + heightRate * control.step_s;
    target.position_m = [rest(1) * ones(1, n);
        rest(2) + follow .* deckLateral(1, :);
        rest(3) - skid - commandedHeight - follow .* deckHeight(1, :)];
    target.velocity_mps = [zeros(1, n);
        follow .* deckLateral(2, :);
        -heightRate - follow .* deckHeight(2, :)];

    target.leanShare = 1 - strategy.levelOut * (descending & knownHeight < guidance.levelHeight_m);
    [rotor, integral] = shipland.aircraft.flightControl(state, own(1:3, :), own(4:6, :), target, ...
        integral, parameters);
    wake = 1 + (parameters.wind.wakeFactor - 1) * ...
        exp(-max(height, 0) / parameters.wind.wakeHeight_m);
    wind = meanWind + gustSd .* gust .* wake;
    previous = state;
    k1 = shipland.aircraft.derivative(state, rotor, wind, height + skid, parameters);
    k2 = shipland.aircraft.derivative(state + k1 * control.step_s / 2, rotor, wind, ...
        height + skid, parameters);
    k3 = shipland.aircraft.derivative(state + k2 * control.step_s / 2, rotor, wind, ...
        height + skid, parameters);
    k4 = shipland.aircraft.derivative(state + k3 * control.step_s, rotor, wind, height + skid, ...
        parameters);
    state = state + (k1 + 2 * k2 + 2 * k3 + k4) * control.step_s / 6;
    state(7:10, :) = state(7:10, :) ./ sqrt(sum(state(7:10, :).^2, 1));
    state(:, ~active) = previous(:, ~active);

    [draws, randomState] = shipland.random.normal(randomState, 9 * n);
    draws = reshape(draws, 9, n);
    keep = exp(-control.step_s ./ gustTime);
    gust = keep .* gust + sqrt(1 - keep.^2) .* draws(1:3, :);
    keepOwn = exp(-control.step_s / control.ownErrorTime_s);
    ownError = keepOwn * ownError + sqrt(1 - keepOwn^2) * draws(4:9, :);

    if recordColumn && active(recordColumn) && mod(k - 1, 20) == 0
        column = recordColumn;
        history(:, end + 1) = [now; %#ok<AGROW>
            state(1:3, column);
            state(7:10, column);
            height(column);
            knownHeight(column);
            descending(column);
            packetAge(column);
            spot(:, column);
            spotVelocity(3, column);
            sum(state(14:17, column))];
    end
end

limits = parameters.landing;
result.inLimits = result.landed & result.closingSpeed_mps <= limits.touchdownSinkRateLimit_mps & ...
    result.offset_m <= limits.positionLimit_m ...
    & result.slidingSpeed_mps <= limits.slidingSpeedLimit_mps & ...
        result.tilt_rad <= limits.deckTiltLimit_rad;
result.aborts = aborts;
result.lastCommit_s = committedAt;
result.history = history;
result.historyRows = {'time_s', 'x', 'y', 'z', 'q0', 'q1', 'q2', 'q3', 'height_m', ...
    'knownHeight_m', 'descending', 'packetAge_s', 'spotX', 'spotY', 'spotZ', 'spotRateZ_mps', ...
    'thrust_N'};
end

function seconds = descentTime(height, guidance)
% Time to come down from height on the commanded closing-speed profile.
slowBelow = guidance.flareHeight_m * guidance.touchdownSpeed_mps / guidance.descentSpeed_mps;
fast = max(0, height - guidance.flareHeight_m) / guidance.descentSpeed_mps;
flare = guidance.flareHeight_m / guidance.descentSpeed_mps * ...
    log(max(min(height, guidance.flareHeight_m), slowBelow) / slowBelow);
seconds = fast + flare + min(height, slowBelow) / guidance.touchdownSpeed_mps;
end

function down = downAxis(attitude)
down = [2 * (attitude(2, :) .* attitude(4, :) + attitude(1, :) .* attitude(3, :));
    2 * (attitude(3, :) .* attitude(4, :) - attitude(1, :) .* attitude(2, :));
    1 - 2 * (attitude(2, :).^2 + attitude(3, :).^2)];
end

function allowed = landingAllowed(data, time_s, timeLeft_s, strategy, parameters)
% Whether the forecast keeps the touchdown inside its limits with their margins. An aircraft that
% follows the deck cancels its rise speed, so only the tilt matters to it.
landing = parameters.landing;
decision = round(time_s * parameters.prediction.sampleRate_Hz) + 1;
ahead = min(size(data.forecast, 1), ...
    max(1, round(timeLeft_s * parameters.prediction.sampleRate_Hz)));
index = sub2ind([size(data.forecast, 1), size(data.forecast, 2)], ahead, decision);
rise = data.forecast(:, :, 1);
roll = data.forecast(:, :, 2);
pitch = data.forecast(:, :, 3);
tilt = acos(cos(roll(index)) .* cos(pitch(index)));
allowed = tilt <= landing.deckTiltLimit_rad - landing.tiltMargin_rad;
if ~strategy.followDeck
    allowed = allowed & rise(index) <= landing.touchdownSinkRateLimit_mps - ...
        parameters.guidance.touchdownSpeed_mps - landing.riseSpeedMargin_mps;
end
end
