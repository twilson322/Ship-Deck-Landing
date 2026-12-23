function study = navigationStudy(parameters)
%NAVIGATIONSTUDY How well the aircraft knows the landing spot's height, rise speed and side-to-side
%   position at the present moment, from ship packets that arrive late, out of order or not at all.
%   For parameters.navigation.seedCount seas it simulates the ship's sensors and the data link, runs
%   four estimators on the packets and scores each one every processing tick against the true deck
%   motion. It repeats the height estimate across parameters.navigation.latencySweep_s and
%   parameters.navigation.lossSweep, bins the default link's errors by the age of the newest packet,
%   checks the filter's own error estimate against its actual error at each scale of its process
%   noise in parameters.navigation.noiseScaleSweep, and measures the filter's forecast
%   parameters.landing.descentDuration_s ahead.
nav = parameters.navigation;
step = 1 / nav.processingRate_Hz;
ticksPerPacket = round(nav.processingRate_Hz / nav.packetRate_Hz);
bufferTicks = round(nav.bufferDuration_s / step);
recordTicks = round(nav.recordDuration_s / step);
queryTick = (round(nav.warmUp_s / step):recordTicks)';
sendTick = (0:ticksPerPacket:recordTicks)';
forecastTicks = round(parameters.landing.descentDuration_s / step);
forecastQuery = queryTick(1:round(parameters.prediction.decisionSpacing_s / step):end);
forecastQuery = forecastQuery(forecastQuery + forecastTicks <= recordTicks);
methods = {'hold', 'extrapolate', 'filterOnArrival', 'filterAtTimestamp'};
tableSteps = round(10 / step);

spectra = shipland.nav.deckSpectra(parameters);
model.height = shipland.nav.fitDeckModel(spectra.frequency_radps, spectra.height_m2spr, parameters);
model.lateral = shipland.nav.fitDeckModel(spectra.frequency_radps, spectra.lateral_m2spr, ...
    parameters);
tables.height = shipland.nav.transitionTables(model.height, step, tableSteps);
tables.lateral = shipland.nav.transitionTables(model.lateral, step, tableSteps);
noise.height = [parameters.prediction.heightNoise_m, parameters.prediction.speedNoise_mps];
noise.lateral = [nav.lateralNoise_m, nav.lateralSpeedNoise_mps];

configs = struct('name', {}, 'latencyBase_s', {}, 'latencyJitterMean_s', {}, 'lossProbability', {});
configs(end + 1) = struct('name', 'default', 'latencyBase_s', nav.latencyBase_s, ...
    'latencyJitterMean_s', nav.latencyJitterMean_s, 'lossProbability', nav.lossProbability);
jitterShare = nav.latencyJitterMean_s / (nav.latencyBase_s + nav.latencyJitterMean_s);
for latency = nav.latencySweep_s
    configs(end + 1) = struct('name', 'latency', 'latencyBase_s', (1 - jitterShare) * latency, ... %#ok<AGROW>
        'latencyJitterMean_s', jitterShare * latency, 'lossProbability', nav.lossProbability);
end
for loss = nav.lossSweep
    configs(end + 1) = struct('name', 'loss', 'latencyBase_s', nav.latencyBase_s, ... %#ok<AGROW>
        'latencyJitterMean_s', nav.latencyJitterMean_s, 'lossProbability', loss);
end

ageBins = round(nav.maxAge_s / nav.ageBin_s);
squared = zeros(numel(configs), numel(methods), 2);
lateralSquared = zeros(numel(methods), 2);
truthSquared = zeros(1, 4);
ageSquared = zeros(ageBins, numel(methods), 2);
ageCount = zeros(ageBins, 1);
heightErrors = cell(numel(methods), 1);
scaledTables = cell(numel(nav.noiseScaleSweep), 1);
scaledModels = cell(numel(nav.noiseScaleSweep), 1);
for noiseScaleIndex = 1:numel(nav.noiseScaleSweep)
    scaledModels{noiseScaleIndex} = model.height;
    scaledModels{noiseScaleIndex}.Q = nav.noiseScaleSweep(noiseScaleIndex) * model.height.Q;
    scaledModels{noiseScaleIndex}.stationaryCovariance = nav.noiseScaleSweep(noiseScaleIndex) * ...
        model.height.stationaryCovariance;
    scaledTables{noiseScaleIndex} = shipland.nav.transitionTables(scaledModels{noiseScaleIndex}, ...
        step, tableSteps);
end
scaledSquared = zeros(numel(nav.noiseScaleSweep), 3);
forecastSquared = zeros(1, 2);
forecastTruthSquared = zeros(1, 2);
link = struct('sent', 0, 'lost', 0, 'latencySum', 0, 'reordered', 0);
samples = 0;
for seed = 1:nav.seedCount
    variant = parameters;
    variant.sea.seed = seed;
    deck = ...
        shipland.ship.deckMotion(shipland.ship.shipMotion(shipland.sea.synthesizeSea(variant), ...
        variant), (0:recordTicks) * step, variant);
    truth.height = -(deck.spotPosition_m(3, :)' - variant.ship.landingSpotOffset_m(3));
    truth.rise = -deck.spotVelocity_mps(3, :)';
    truth.lateral = deck.spotPosition_m(2, :)' - variant.ship.landingSpotOffset_m(2);
    truth.lateralSpeed = deck.spotVelocity_mps(2, :)';
    truthSquared = truthSquared + ...
        [sum(truth.height(queryTick + 1).^2), sum(truth.rise(queryTick + 1).^2), ...
        sum(truth.lateral(queryTick + 1).^2), sum(truth.lateralSpeed(queryTick + 1).^2)];
    samples = samples + numel(queryTick);

    sensorStream = 3;
    [sensorNoise, ~] = shipland.random.normal(shipland.random.seedStream(seed, sensorStream), ...
        4 * numel(sendTick));
    sensorNoise = reshape(sensorNoise, [], 4);
    heightPackets.sendTick = sendTick;
    heightPackets.position = truth.height(sendTick + 1) + noise.height(1) * sensorNoise(:, 1);
    heightPackets.velocity = truth.rise(sendTick + 1) + noise.height(2) * sensorNoise(:, 2);
    lateralPackets.sendTick = sendTick;
    lateralPackets.position = truth.lateral(sendTick + 1) + noise.lateral(1) * sensorNoise(:, 3);
    lateralPackets.velocity = truth.lateralSpeed(sendTick + 1) + ...
        noise.lateral(2) * sensorNoise(:, 4);

    for generator = 1:numel(configs)
        linked = variant;
        linked.navigation.latencyBase_s = configs(generator).latencyBase_s;
        linked.navigation.latencyJitterMean_s = configs(generator).latencyJitterMean_s;
        linked.navigation.lossProbability = configs(generator).lossProbability;
        arrival = shipland.nav.linkArrivals(sendTick * step, linked, seed);
        arrivalTick = ceil(arrival / step - 1e-9);
        heightPackets.arrivalTick = arrivalTick;
        for methodIndex = 1:numel(methods)
            estimate = shipland.nav.estimateDeck(methods{methodIndex}, heightPackets, queryTick, ...
                tables.height, model.height, noise.height, bufferTicks);
            heightError = estimate.position - truth.height(queryTick + 1);
            riseError = estimate.velocity - truth.rise(queryTick + 1);
            squared(generator, methodIndex, :) = squared(generator, methodIndex, :) + ...
                reshape([sum(heightError.^2), sum(riseError.^2)], 1, 1, 2);
            if generator > 1
                continue
            end
            heightErrors{methodIndex} = [heightErrors{methodIndex}; heightError];
            age = shipland.nav.newestPacketAge(heightPackets, queryTick);
            bin = min(ageBins, floor(age * step / nav.ageBin_s) + 1);
            ageSquared(:, methodIndex, 1) = ageSquared(:, methodIndex, 1) + ...
                accumarray(bin, heightError.^2, [ageBins, 1]);
            ageSquared(:, methodIndex, 2) = ageSquared(:, methodIndex, 2) + ...
                accumarray(bin, riseError.^2, [ageBins, 1]);
            if methodIndex == 1
                ageCount = ageCount + accumarray(bin, 1, [ageBins, 1]);
            end
            if strcmp(methods{methodIndex}, 'filterAtTimestamp')
                for noiseScaleIndex = 1:numel(nav.noiseScaleSweep)
                    scaled = shipland.nav.estimateDeck(methods{methodIndex}, heightPackets, ...
                        queryTick, scaledTables{noiseScaleIndex}, scaledModels{noiseScaleIndex}, ...
                        noise.height, bufferTicks);
                    scaledError = scaled.position - truth.height(queryTick + 1);
                    scaledSquared(noiseScaleIndex, :) = scaledSquared(noiseScaleIndex, :) + ...
                        [sum(scaledError.^2), ...
                        sum((scaled.velocity - truth.rise(queryTick + 1)).^2), ...
                        sum(scaledError.^2 ./ scaled.variance)];
                end
                shifted = heightPackets;
                shifted.arrivalTick = arrivalTick + forecastTicks;
                forecast = shipland.nav.estimateDeck(methods{methodIndex}, shifted, ...
                    forecastQuery + forecastTicks, tables.height, model.height, noise.height, ...
                    bufferTicks);
                future = forecastQuery + forecastTicks + 1;
                forecastSquared = forecastSquared + ...
                    [sum((forecast.position - truth.height(future)).^2), ...
                    sum((forecast.velocity - truth.rise(future)).^2)];
                forecastTruthSquared = forecastTruthSquared + ...
                    [sum(truth.height(future).^2), sum(truth.rise(future).^2)];
            end
            lateralPackets.arrivalTick = arrivalTick;
            lateral = shipland.nav.estimateDeck(methods{methodIndex}, lateralPackets, queryTick, ...
                tables.lateral, model.lateral, noise.lateral, bufferTicks);
            lateralSquared(methodIndex, :) = lateralSquared(methodIndex, :) + ...
                [sum((lateral.position - truth.lateral(queryTick + 1)).^2), ...
                sum((lateral.velocity - truth.lateralSpeed(queryTick + 1)).^2)];
        end
        if generator == 1
            received = isfinite(arrival);
            link.sent = link.sent + numel(arrival);
            link.lost = link.lost + sum(~received);
            link.latencySum = link.latencySum + sum(arrival(received) - sendTick(received) * step);
            arrivedInOrder = arrival(received);
            link.reordered = link.reordered + ...
                sum(arrivedInOrder(1:end - 1) > arrivedInOrder(2:end));
        end
    end
    fprintf('navigation seed %2d done\n', seed);
end

study.parameters = parameters;
study.methods = methods;
study.configs = configs;
study.spectra = spectra;
study.model = model;
study.truthRms = sqrt(truthSquared / samples);
study.rmsError = sqrt(squared / samples);
study.lateralRmsError = sqrt(lateralSquared / samples);
study.heightError99_m = cellfun(@(errors) prctile99(abs(errors)), heightErrors);
study.ageBinEdges_s = (0:ageBins)' * nav.ageBin_s;
study.ageShare = ageCount / sum(ageCount);
study.ageRmsError = sqrt(ageSquared ./ max(ageCount, 1));
study.noiseScale.scale = nav.noiseScaleSweep;
study.noiseScale.heightRmsError_m = sqrt(scaledSquared(:, 1) / samples)';
study.noiseScale.riseRmsError_mps = sqrt(scaledSquared(:, 2) / samples)';
study.noiseScale.meanNormalizedSquaredError = (scaledSquared(:, 3) / samples)';
study.meanNormalizedSquaredError = ...
    study.noiseScale.meanNormalizedSquaredError(nav.noiseScaleSweep == 1);
study.forecastNormalizedError = sqrt(forecastSquared ./ forecastTruthSquared);
study.link.lostFraction = link.lost / link.sent;
study.link.meanLatency_s = link.latencySum / (link.sent - link.lost);
study.link.reorderedFraction = link.reordered / (link.sent - link.lost);
end

function value = prctile99(values)
sorted = sort(values(:));
value = sorted(max(1, ceil(0.99 * numel(sorted))));
end
