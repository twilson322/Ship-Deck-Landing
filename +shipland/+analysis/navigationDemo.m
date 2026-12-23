function nav = navigationDemo(parameters, sampleTime)
%NAVIGATIONDEMO What the aircraft knows about the landing spot's height during the interactive
%   page's stretch of seed 1's sea, at each sampleTime (s). For the default data link and for one
%   with parameters.demo.slowLinkLatency_s mean delay, it gives the height error of holding the
%   newest packet and of the filter that applies packets at their timestamps, the age of the newest
%   packet, and the link outages. Both links lose the same packets, so they differ only in delay.
settings = parameters.navigation;
step = 1 / settings.processingRate_Hz;
ticksPerPacket = round(settings.processingRate_Hz / settings.packetRate_Hz);
queryTick = round(sampleTime(:) / step);
finalTick = queryTick(end);
sendTick = (0:ticksPerPacket:finalTick)';
seed = 1;

variant = parameters;
variant.sea.seed = seed;
deck = shipland.ship.deckMotion(shipland.ship.shipMotion(shipland.sea.synthesizeSea(variant), ...
    variant), (0:finalTick) * step, variant);
height = -(deck.spotPosition_m(3, :)' - variant.ship.landingSpotOffset_m(3));
rise = -deck.spotVelocity_mps(3, :)';
noiseSd = [parameters.prediction.heightNoise_m, parameters.prediction.speedNoise_mps];
sensorStream = 3;
[sensorNoise, ~] = shipland.random.normal(shipland.random.seedStream(seed, sensorStream), ...
    2 * numel(sendTick));
packets.sendTick = sendTick;
packets.position = height(sendTick + 1) + noiseSd(1) * sensorNoise(1:2:end);
packets.velocity = rise(sendTick + 1) + noiseSd(2) * sensorNoise(2:2:end);

spectra = shipland.nav.deckSpectra(parameters);
model = shipland.nav.fitDeckModel(spectra.frequency_radps, spectra.height_m2spr, parameters);
tables = shipland.nav.transitionTables(model, step, round(10 / step));
bufferTicks = round(settings.bufferDuration_s / step);
truth = height(queryTick + 1);

defaultLatency = settings.latencyBase_s + settings.latencyJitterMean_s;
nav.meanLatency_s = [defaultLatency, parameters.demo.slowLinkLatency_s];
for caseIndex = 1:2
    linked = parameters;
    scale = nav.meanLatency_s(caseIndex) / defaultLatency;
    linked.navigation.latencyBase_s = scale * settings.latencyBase_s;
    linked.navigation.latencyJitterMean_s = scale * settings.latencyJitterMean_s;
    [arrival, outages] = shipland.nav.linkArrivals(sendTick * step, linked, seed);
    packets.arrivalTick = ceil(arrival / step - 1e-9);
    held = shipland.nav.estimateDeck('hold', packets, queryTick, tables, model, noiseSd, ...
        bufferTicks);
    filtered = shipland.nav.estimateDeck('filterAtTimestamp', packets, queryTick, tables, model, ...
        noiseSd, bufferTicks);
    nav.link(caseIndex).holdError_m = held.position - truth;
    nav.link(caseIndex).filterError_m = filtered.position - truth;
    nav.link(caseIndex).newestAge_s = shipland.nav.newestPacketAge(packets, queryTick) * step;
end
nav.outages_s = outages;
end
