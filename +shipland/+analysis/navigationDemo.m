function nav = navigationDemo(p, sampleTime)
%NAVIGATIONDEMO What the aircraft knows about the landing spot's height during the interactive page's
%   stretch of seed 1's sea, at each sampleTime (s). For the default data link and for one with
%   p.demo.slowLinkLatency_s mean delay, it gives the height error of holding the newest packet and of
%   the filter that applies packets at their timestamps, the age of the newest packet, and the link
%   outages. Both links lose the same packets, so they differ only in delay.
settings = p.navigation;
step = 1 / settings.processingRate_Hz;
ticksPerPacket = round(settings.processingRate_Hz / settings.packetRate_Hz);
queryTick = round(sampleTime(:) / step);
finalTick = queryTick(end);
sendTick = (0:ticksPerPacket:finalTick)';
seed = 1;

q = p;
q.sea.seed = seed;
deck = shipland.ship.deckMotion(shipland.ship.shipMotion(shipland.sea.synthesizeSea(q), q), (0:finalTick) * step, q);
height = -(deck.spotPosition_m(3, :)' - q.ship.landingSpotOffset_m(3));
rise = -deck.spotVelocity_mps(3, :)';
noiseSd = [p.prediction.heightNoise_m, p.prediction.speedNoise_mps];
sensorStream = 3;
[sensorNoise, ~] = shipland.random.normal(shipland.random.seedStream(seed, sensorStream), 2 * numel(sendTick));
packets.sendTick = sendTick;
packets.position = height(sendTick + 1) + noiseSd(1) * sensorNoise(1:2:end);
packets.velocity = rise(sendTick + 1) + noiseSd(2) * sensorNoise(2:2:end);

spectra = shipland.nav.deckSpectra(p);
model = shipland.nav.fitDeckModel(spectra.frequency_radps, spectra.height_m2spr, p);
tables = shipland.nav.transitionTables(model, step, round(10 / step));
bufferTicks = round(settings.bufferDuration_s / step);
truth = height(queryTick + 1);

defaultLatency = settings.latencyBase_s + settings.latencyJitterMean_s;
nav.meanLatency_s = [defaultLatency, p.demo.slowLinkLatency_s];
for k = 1:2
    linked = p;
    scale = nav.meanLatency_s(k) / defaultLatency;
    linked.navigation.latencyBase_s = scale * settings.latencyBase_s;
    linked.navigation.latencyJitterMean_s = scale * settings.latencyJitterMean_s;
    [arrival, outages] = shipland.nav.linkArrivals(sendTick * step, linked, seed);
    packets.arrivalTick = ceil(arrival / step - 1e-9);
    held = shipland.nav.estimateDeck('hold', packets, queryTick, tables, model, noiseSd, bufferTicks);
    filtered = shipland.nav.estimateDeck('filterAtTimestamp', packets, queryTick, tables, model, noiseSd, bufferTicks);
    nav.link(k).holdError_m = held.position - truth;
    nav.link(k).filterError_m = filtered.position - truth;
    nav.link(k).newestAge_s = shipland.nav.newestPacketAge(packets, queryTick) * step;
end
nav.outages_s = outages;
end
