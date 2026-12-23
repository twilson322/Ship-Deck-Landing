function data = landingData(p, seed)
%LANDINGDATA Everything about the deck that landings in one sea need, on the navigation tick:
%   the true deck motion, what the aircraft's filter makes of the ship's packets, the newest packet's
%   age, and the forecasts made at each decision time.
%   A decision at time t only uses ship samples measured before t - p.guidance.decisionDelay_s.
nav = p.navigation;
step = 1 / nav.processingRate_Hz;
tick = (0:round(p.study.recordDuration_s / step))';
q = p;
q.sea.seed = seed;
motion = shipland.ship.shipMotion(shipland.sea.synthesizeSea(q), q);
data.step_s = step;
data.deck = shipland.ship.deckMotion(motion, tick * step, q);

spectra = shipland.nav.deckSpectra(q);
sendTick = (0:round(nav.processingRate_Hz / nav.packetRate_Hz):tick(end))';
sensorStream = 3;
[noise, ~] = shipland.random.normal(shipland.random.seedStream(seed, sensorStream), 4 * numel(sendTick));
noise = reshape(noise, [], 4);
arrival = shipland.nav.linkArrivals(sendTick * step, q, seed);
packets.sendTick = sendTick;
packets.arrivalTick = ceil(arrival / step - 1e-9);
bufferTicks = round(nav.bufferDuration_s / step);
rest = p.ship.landingSpotOffset_m;
spot = data.deck.spotPosition_m;
spotRate = data.deck.spotVelocity_mps;
axes = struct('name', {'lateral', 'height'}, 'spectrum', {spectra.lateral_m2spr, spectra.height_m2spr}, ...
    'position', {spot(2, :)' - rest(2), -(spot(3, :)' - rest(3))}, 'velocity', {spotRate(2, :)', -spotRate(3, :)'}, ...
    'noise', {[nav.lateralNoise_m, nav.lateralSpeedNoise_mps], [p.prediction.heightNoise_m, p.prediction.speedNoise_mps]});
for k = 1:numel(axes)
    model = shipland.nav.fitDeckModel(spectra.frequency_radps, axes(k).spectrum, q);
    tables = shipland.nav.transitionTables(model, step, round(10 / step));
    packets.position = axes(k).position(sendTick + 1) + axes(k).noise(1) * noise(:, 2 * k - 1);
    packets.velocity = axes(k).velocity(sendTick + 1) + axes(k).noise(2) * noise(:, 2 * k);
    estimate = shipland.nav.estimateDeck('filterAtTimestamp', packets, tick, tables, model, axes(k).noise, bufferTicks);
    data.estimate.(axes(k).name) = [estimate.position(:)'; estimate.velocity(:)'];
end
data.estimate.packetAge_s = shipland.nav.newestPacketAge(packets, tick)' * step;

rate = p.prediction.sampleRate_Hz;
t = (0:1 / rate:p.study.recordDuration_s)';
measured = shipland.predict.deckMeasurements(motion, t, q, seed);
signals = {'riseSpeed_mps', 'roll_rad', 'pitch_rad'};
window = p.prediction.window_s * rate;
late = round(p.guidance.decisionDelay_s * rate);
horizon = p.prediction.horizon_s * rate;
data.forecast = nan(horizon, numel(t), numel(signals));
for k = 1:numel(signals)
    x = measured.(signals{k});
    for n = window + late:numel(t)
        history = x(n - late - window + 1:n - late);
        model = shipland.predict.fitAutoregressive(history, p.prediction.order);
        ahead = shipland.predict.forecastAutoregressive(model, history, horizon + late);
        data.forecast(:, n, k) = ahead(late + 1:end);
    end
end
data.decisionTime_s = t';
end
