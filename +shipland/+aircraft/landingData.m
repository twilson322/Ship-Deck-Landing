function data = landingData(parameters, seed)
%LANDINGDATA Everything about the deck that landings in one sea need, on the navigation tick: the
%   true deck motion, what the aircraft's filter makes of the ship's packets, the newest packet's
%   age, and the forecasts made at each decision time. A decision at time t only uses ship samples
%   measured before t - parameters.guidance.decisionDelay_s.
nav = parameters.navigation;
step = 1 / nav.processingRate_Hz;
tick = (0:round(parameters.study.recordDuration_s / step))';
variant = parameters;
variant.sea.seed = seed;
motion = shipland.ship.shipMotion(shipland.sea.synthesizeSea(variant), variant);
data.step_s = step;
data.deck = shipland.ship.deckMotion(motion, tick * step, variant);

spectra = shipland.nav.deckSpectra(variant);
sendTick = (0:round(nav.processingRate_Hz / nav.packetRate_Hz):tick(end))';
sensorStream = 3;
[noise, ~] = shipland.random.normal(shipland.random.seedStream(seed, sensorStream), ...
    4 * numel(sendTick));
noise = reshape(noise, [], 4);
arrival = shipland.nav.linkArrivals(sendTick * step, variant, seed);
packets.sendTick = sendTick;
packets.arrivalTick = ceil(arrival / step - 1e-9);
bufferTicks = round(nav.bufferDuration_s / step);
rest = parameters.ship.landingSpotOffset_m;
spot = data.deck.spotPosition_m;
spotRate = data.deck.spotVelocity_mps;
axes = struct('name', {'lateral', 'height'}, 'spectrum', ...
    {spectra.lateral_m2spr, spectra.height_m2spr}, ...
    'position', {spot(2, :)' - rest(2), -(spot(3, :)' - rest(3))}, 'velocity', ...
        {spotRate(2, :)', -spotRate(3, :)'}, ...
    'noise', {[nav.lateralNoise_m, nav.lateralSpeedNoise_mps], ...
        [parameters.prediction.heightNoise_m, parameters.prediction.speedNoise_mps]});
for axisIndex = 1:numel(axes)
    model = shipland.nav.fitDeckModel(spectra.frequency_radps, axes(axisIndex).spectrum, variant);
    tables = shipland.nav.transitionTables(model, step, round(10 / step));
    packets.position = axes(axisIndex).position(sendTick + 1) + ...
        axes(axisIndex).noise(1) * noise(:, 2 * axisIndex - 1);
    packets.velocity = axes(axisIndex).velocity(sendTick + 1) + ...
        axes(axisIndex).noise(2) * noise(:, 2 * axisIndex);
    estimate = shipland.nav.estimateDeck('filterAtTimestamp', packets, tick, tables, model, ...
        axes(axisIndex).noise, bufferTicks);
    data.estimate.(axes(axisIndex).name) = [estimate.position(:)'; estimate.velocity(:)'];
end
data.estimate.packetAge_s = shipland.nav.newestPacketAge(packets, tick)' * step;

rate = parameters.prediction.sampleRate_Hz;
time = (0:1 / rate:parameters.study.recordDuration_s)';
measured = shipland.predict.deckMeasurements(motion, time, variant, seed);
signals = {'riseSpeed_mps', 'roll_rad', 'pitch_rad'};
window = parameters.prediction.window_s * rate;
late = round(parameters.guidance.decisionDelay_s * rate);
horizon = parameters.prediction.horizon_s * rate;
data.forecast = nan(horizon, numel(time), numel(signals));
for axisIndex = 1:numel(signals)
    signal = measured.(signals{axisIndex});
    for n = window + late:numel(time)
        history = signal(n - late - window + 1:n - late);
        model = shipland.predict.fitAutoregressive(history, parameters.prediction.order);
        ahead = shipland.predict.forecastAutoregressive(model, history, horizon + late);
        data.forecast(:, n, axisIndex) = ahead(late + 1:end);
    end
end
data.decisionTime_s = time';
end
