function study = predictionStudy(p)
%PREDICTIONSTUDY How well the deck's motion can be predicted from ship sensor data, and how much that
%   prediction improves the choice of when to land.
%   For each of p.prediction.seedCount seas, every p.prediction.decisionSpacing_s seconds it fits an
%   autoregressive model to the last p.prediction.window_s seconds of noisy measurements of the landing
%   spot's height and rise speed and the ship's roll and pitch, and forecasts each p.prediction.horizon_s
%   seconds ahead. Errors are measured against the noise-free motion that follows, which the fit never
%   sees. At each of those moments it also records the landing decision: commit now and touch down
%   p.landing.descentDuration_s later, or wait. For comparison, a model fitted once on an hour of a
%   different sea of the same sea state forecasts from the same moments without refitting.
rate = p.prediction.sampleRate_Hz;
windowSamples = round(p.prediction.window_s * rate);
horizonSamples = round(p.prediction.horizon_s * rate);
descentSamples = round(p.landing.descentDuration_s * rate);
decisionStep = round(p.prediction.decisionSpacing_s * rate);
order = p.prediction.order;
signals = {'height_m', 'riseSpeed_mps', 'roll_rad', 'pitch_rad'};
t = (0:1 / rate:p.study.recordDuration_s)';
origins = (windowSamples:decisionStep:numel(t) - horizonSamples)';

squaredError = zeros(horizonSamples, numel(signals));
persistenceSquaredError = zeros(horizonSamples, numel(signals));
offlineSquaredError = zeros(horizonSamples, numel(signals));
truthSquared = zeros(1, numel(signals));
predictionCount = 0;
seeds = (1:p.prediction.seedCount)';
decisions = cell(numel(seeds), 1);
for s = 1:numel(seeds)
    q = p;
    q.sea.seed = seeds(s);
    motion = shipland.ship.shipMotion(shipland.sea.synthesizeSea(q), q);
    measured = shipland.predict.deckMeasurements(motion, t, q, seeds(s));
    deck = shipland.ship.deckMotion(motion, t, q);
    truth.height_m = -(deck.spotPosition_m(3, :)' - q.ship.landingSpotOffset_m(3));
    truth.riseSpeed_mps = -deck.spotVelocity_mps(3, :)';
    truth.roll_rad = deck.roll_rad';
    truth.pitch_rad = deck.pitch_rad';

    training = offlineTraining(q, seeds(s), rate);
    forecastAtTouchdown = zeros(numel(origins), numel(signals));
    for k = 1:numel(signals)
        x = measured.(signals{k});
        offlineModel = shipland.predict.fitAutoregressive(training.(signals{k}), order);
        exact = truth.(signals{k});
        truthSquared(k) = truthSquared(k) + sum(exact(origins).^2);
        for o = 1:numel(origins)
            history = x(origins(o) - windowSamples + 1:origins(o));
            model = shipland.predict.fitAutoregressive(history, order);
            forecast = shipland.predict.forecastAutoregressive(model, history, horizonSamples);
            future = exact(origins(o) + (1:horizonSamples));
            squaredError(:, k) = squaredError(:, k) + (forecast - future).^2;
            persistenceSquaredError(:, k) = persistenceSquaredError(:, k) + (history(end) - future).^2;
            offlineForecast = shipland.predict.forecastAutoregressive(offlineModel, history, horizonSamples);
            offlineSquaredError(:, k) = offlineSquaredError(:, k) + (offlineForecast - future).^2;
            forecastAtTouchdown(o, k) = forecast(descentSamples);
        end
    end
    predictionCount = predictionCount + numel(origins);

    touchdown = origins + descentSamples;
    decisions{s} = [repmat(seeds(s), numel(origins), 1), t(origins), ...
        forecastAtTouchdown(:, 2), deckTilt(forecastAtTouchdown(:, 3), forecastAtTouchdown(:, 4)), ...
        truth.riseSpeed_mps(touchdown), deckTilt(truth.roll_rad(touchdown), truth.pitch_rad(touchdown))];
    if s == 1
        study.demo = demoRecord(q, t, origins, decisions{s});
    end
    fprintf('prediction seed %2d: %d forecasts per signal\n', seeds(s), numel(origins));
end

study.parameters = p;
study.signals = signals;
study.horizon_s = (1:horizonSamples)' / rate;
truthRms = sqrt(truthSquared / predictionCount);
study.truthRms = truthRms;
study.normalizedError = sqrt(squaredError / predictionCount) ./ truthRms;
study.persistenceNormalizedError = sqrt(persistenceSquaredError / predictionCount) ./ truthRms;
study.offlineNormalizedError = sqrt(offlineSquaredError / predictionCount) ./ truthRms;
study.decisionColumns = {'seed', 'time_s', 'predictedRise_mps', 'predictedTilt_rad', 'actualRise_mps', 'actualTilt_rad'};
study.decisions = vertcat(decisions{:});
[study.outcome, go, success] = landingOutcomes(study.decisions, p, p.landing.riseSpeedMargin_mps);
closingSpeed = study.decisions(:, 5) + p.landing.descentSpeed_mps;
study.closingSpeedAtRandomTime_mps = closingSpeed;
study.closingSpeedWhenAllowed_mps = closingSpeed(go);
study.failedWhenAllowed = study.decisions(go & ~success, :);
for m = 1:numel(p.landing.marginSweep_mps)
    study.marginSweep(m) = landingOutcomes(study.decisions, p, p.landing.marginSweep_mps(m));
end
end

function training = offlineTraining(p, seed, rate)
q = p;
q.sea.seed = seed + p.prediction.offlineSeedOffset;
motion = shipland.ship.shipMotion(shipland.sea.synthesizeSea(q), q);
training = shipland.predict.deckMeasurements(motion, (0:1 / rate:p.prediction.offlineTraining_s)', q, q.sea.seed);
end

function tilt = deckTilt(roll, pitch)
% Angle between the deck's normal and vertical.
tilt = acos(min(1, cos(roll) .* cos(pitch)));
end

function [outcome, go, success] = landingOutcomes(decisions, p, margin)
% Success means the touchdown closing speed and the deck tilt are both inside their limits.
l = p.landing;
success = decisions(:, 5) + l.descentSpeed_mps <= l.touchdownSinkRateLimit_mps & decisions(:, 6) <= l.deckTiltLimit_rad;
go = decisions(:, 3) <= l.touchdownSinkRateLimit_mps - l.descentSpeed_mps - margin & decisions(:, 4) <= l.deckTiltLimit_rad - l.tiltMargin_rad;
outcome.margin_mps = margin;
outcome.successAtRandomTime = mean(success);
outcome.successWhenPredictorAllows = mean(success(go));
outcome.fractionOfTimeAllowed = mean(go);
outcome.missedWindows = mean(~go(success));
outcome.meanWait_s = meanWaitForGo(decisions, go, p);
end

function wait = meanWaitForGo(decisions, go, p)
% Average time from a random decision moment until the predictor next allows a landing. A moment with
% no later go in its record counts the time left in the record, so the mean is a lower bound.
waits = zeros(size(go));
for seed = unique(decisions(:, 1))'
    rows = find(decisions(:, 1) == seed);
    nextGo = inf;
    for k = numel(rows):-1:1
        if go(rows(k))
            nextGo = decisions(rows(k), 2);
        end
        waits(rows(k)) = min(nextGo, decisions(rows(end), 2) + p.prediction.decisionSpacing_s) - decisions(rows(k), 2);
    end
end
wait = mean(waits);
end

function demo = demoRecord(p, t, origins, decisions)
% The first p.prediction.demoDuration_s seconds of decisions in seed 1, for the interactive page.
keep = decisions(:, 2) < t(origins(1)) + p.prediction.demoDuration_s;
demo.time_s = decisions(keep, 2);
demo.predictedRise_mps = decisions(keep, 3);
demo.actualRise_mps = decisions(keep, 5);
demo.go = decisions(keep, 3) <= p.landing.touchdownSinkRateLimit_mps - p.landing.descentSpeed_mps - p.landing.riseSpeedMargin_mps ...
    & decisions(keep, 4) <= p.landing.deckTiltLimit_rad - p.landing.tiltMargin_rad;
end
