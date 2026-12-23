function study = predictionStudy(parameters)
%PREDICTIONSTUDY How well the deck's motion can be predicted from ship sensor data, and how much
%   that prediction improves the choice of when to land. For each of parameters.prediction.seedCount
%   seas, every parameters.prediction.decisionSpacing_s seconds it fits an autoregressive model to
%   the last parameters.prediction.window_s seconds of noisy measurements of the landing spot's
%   height and rise speed and the ship's roll and pitch, and forecasts each
%   parameters.prediction.horizon_s seconds ahead. Errors are measured against the noise-free motion
%   that follows, which the fit never sees. At each of those moments it also records the landing
%   decision: commit now and touch down parameters.landing.descentDuration_s later, or wait. For
%   comparison, a model fitted once on an hour of a different sea of the same sea state forecasts
%   from the same moments without refitting.
rate = parameters.prediction.sampleRate_Hz;
windowSamples = round(parameters.prediction.window_s * rate);
horizonSamples = round(parameters.prediction.horizon_s * rate);
descentSamples = round(parameters.landing.descentDuration_s * rate);
decisionStep = round(parameters.prediction.decisionSpacing_s * rate);
order = parameters.prediction.order;
signals = {'height_m', 'riseSpeed_mps', 'roll_rad', 'pitch_rad'};
time = (0:1 / rate:parameters.study.recordDuration_s)';
origins = (windowSamples:decisionStep:numel(time) - horizonSamples)';

squaredError = zeros(horizonSamples, numel(signals));
persistenceSquaredError = zeros(horizonSamples, numel(signals));
offlineSquaredError = zeros(horizonSamples, numel(signals));
truthSquared = zeros(1, numel(signals));
predictionCount = 0;
seeds = (1:parameters.prediction.seedCount)';
decisions = cell(numel(seeds), 1);
for seedIndex = 1:numel(seeds)
    variant = parameters;
    variant.sea.seed = seeds(seedIndex);
    motion = shipland.ship.shipMotion(shipland.sea.synthesizeSea(variant), variant);
    measured = shipland.predict.deckMeasurements(motion, time, variant, seeds(seedIndex));
    deck = shipland.ship.deckMotion(motion, time, variant);
    truth.height_m = -(deck.spotPosition_m(3, :)' - variant.ship.landingSpotOffset_m(3));
    truth.riseSpeed_mps = -deck.spotVelocity_mps(3, :)';
    truth.roll_rad = deck.roll_rad';
    truth.pitch_rad = deck.pitch_rad';

    training = offlineTraining(variant, seeds(seedIndex), rate);
    forecastAtTouchdown = zeros(numel(origins), numel(signals));
    for signalIndex = 1:numel(signals)
        signal = measured.(signals{signalIndex});
        offlineModel = shipland.predict.fitAutoregressive(training.(signals{signalIndex}), order);
        exact = truth.(signals{signalIndex});
        truthSquared(signalIndex) = truthSquared(signalIndex) + sum(exact(origins).^2);
        for outputs = 1:numel(origins)
            history = signal(origins(outputs) - windowSamples + 1:origins(outputs));
            model = shipland.predict.fitAutoregressive(history, order);
            forecast = shipland.predict.forecastAutoregressive(model, history, horizonSamples);
            future = exact(origins(outputs) + (1:horizonSamples));
            squaredError(:, signalIndex) = squaredError(:, signalIndex) + (forecast - future).^2;
            persistenceSquaredError(:, signalIndex) = persistenceSquaredError(:, signalIndex) + ...
                (history(end) - future).^2;
            offlineForecast = shipland.predict.forecastAutoregressive(offlineModel, history, ...
                horizonSamples);
            offlineSquaredError(:, signalIndex) = offlineSquaredError(:, signalIndex) + ...
                (offlineForecast - future).^2;
            forecastAtTouchdown(outputs, signalIndex) = forecast(descentSamples);
        end
    end
    predictionCount = predictionCount + numel(origins);

    touchdown = origins + descentSamples;
    decisions{seedIndex} = [repmat(seeds(seedIndex), numel(origins), 1), time(origins), ...
        forecastAtTouchdown(:, 2), ...
            deckTilt(forecastAtTouchdown(:, 3), forecastAtTouchdown(:, 4)), ...
        truth.riseSpeed_mps(touchdown), ...
            deckTilt(truth.roll_rad(touchdown), truth.pitch_rad(touchdown))];
    if seedIndex == 1
        study.demo = demoRecord(variant, time, origins, decisions{seedIndex});
    end
    fprintf('prediction seed %2d: %d forecasts per signal\n', seeds(seedIndex), numel(origins));
end

study.parameters = parameters;
study.signals = signals;
study.horizon_s = (1:horizonSamples)' / rate;
truthRms = sqrt(truthSquared / predictionCount);
study.truthRms = truthRms;
study.normalizedError = sqrt(squaredError / predictionCount) ./ truthRms;
study.persistenceNormalizedError = sqrt(persistenceSquaredError / predictionCount) ./ truthRms;
study.offlineNormalizedError = sqrt(offlineSquaredError / predictionCount) ./ truthRms;
study.decisionColumns = {'seed', 'time_s', 'predictedRise_mps', 'predictedTilt_rad', ...
    'actualRise_mps', 'actualTilt_rad'};
study.decisions = vertcat(decisions{:});
[study.outcome, goAhead, success] = landingOutcomes(study.decisions, parameters, ...
    parameters.landing.riseSpeedMargin_mps);
closingSpeed = study.decisions(:, 5) + parameters.landing.descentSpeed_mps;
study.closingSpeedAtRandomTime_mps = closingSpeed;
study.closingSpeedWhenAllowed_mps = closingSpeed(goAhead);
study.failedWhenAllowed = study.decisions(goAhead & ~success, :);
for marginIndex = 1:numel(parameters.landing.marginSweep_mps)
    study.marginSweep(marginIndex) = landingOutcomes(study.decisions, parameters, ...
        parameters.landing.marginSweep_mps(marginIndex));
end
end

function training = offlineTraining(parameters, seed, rate)
variant = parameters;
variant.sea.seed = seed + parameters.prediction.offlineSeedOffset;
motion = shipland.ship.shipMotion(shipland.sea.synthesizeSea(variant), variant);
training = shipland.predict.deckMeasurements(motion, ...
    (0:1 / rate:parameters.prediction.offlineTraining_s)', variant, variant.sea.seed);
end

function tilt = deckTilt(roll, pitch)
% Angle between the deck's normal and vertical.
tilt = acos(min(1, cos(roll) .* cos(pitch)));
end

function [outcome, goAhead, success] = landingOutcomes(decisions, parameters, margin)
% Success means the touchdown closing speed and the deck tilt are both inside their limits.
landing = parameters.landing;
success = decisions(:, 5) + landing.descentSpeed_mps <= landing.touchdownSinkRateLimit_mps & ...
    decisions(:, 6) <= landing.deckTiltLimit_rad;
goAhead = decisions(:, 3) <= landing.touchdownSinkRateLimit_mps - landing.descentSpeed_mps - ...
    margin & decisions(:, 4) <= landing.deckTiltLimit_rad - landing.tiltMargin_rad;
outcome.margin_mps = margin;
outcome.successAtRandomTime = mean(success);
outcome.successWhenPredictorAllows = mean(success(goAhead));
outcome.fractionOfTimeAllowed = mean(goAhead);
outcome.missedWindows = mean(~goAhead(success));
outcome.meanWait_s = meanWaitForGo(decisions, goAhead, parameters);
end

function wait = meanWaitForGo(decisions, goAhead, parameters)
% Average time from a random decision moment until the predictor next allows a landing. A moment
% with no later goAhead in its record counts the time left in the record, so the mean is a lower
% bound.
waits = zeros(size(goAhead));
for seed = unique(decisions(:, 1))'
    rows = find(decisions(:, 1) == seed);
    nextGo = inf;
    for row = numel(rows):-1:1
        if goAhead(rows(row))
            nextGo = decisions(rows(row), 2);
        end
        waits(rows(row)) = min(nextGo, decisions(rows(end), 2) + ...
            parameters.prediction.decisionSpacing_s) - decisions(rows(row), 2);
    end
end
wait = mean(waits);
end

function demo = demoRecord(parameters, time, origins, decisions)
% The first parameters.prediction.demoDuration_s seconds of decisions in seed 1, for the interactive
% page.
keep = decisions(:, 2) < time(origins(1)) + parameters.prediction.demoDuration_s;
demo.time_s = decisions(keep, 2);
demo.predictedRise_mps = decisions(keep, 3);
demo.actualRise_mps = decisions(keep, 5);
demo.go = decisions(keep, 3) <= parameters.landing.touchdownSinkRateLimit_mps - ...
    parameters.landing.descentSpeed_mps - parameters.landing.riseSpeedMargin_mps ...
    & decisions(keep, 4) <= parameters.landing.deckTiltLimit_rad - ...
        parameters.landing.tiltMargin_rad;
end
