function testTimestampFilterHandlesReordering()
%Applying packets at their timestamps gives the same estimate however late or out of order they
%arrive, once all have arrived: the result equals processing them in time order. With no delay, the
%filter that ignores timestamps gives the same answer.
parameters = shipland.defaultParameters();
parameters.navigation.modeCount = 6;
spectra = shipland.nav.deckSpectra(parameters);
model = shipland.nav.fitDeckModel(spectra.frequency_radps, spectra.height_m2spr, parameters);
tables = shipland.nav.transitionTables(model, 0.02, 600);
noiseSd = [0.02, 0.02];
packets.sendTick = (0:5:1500)';
packets.position = sin(0.8 * packets.sendTick * 0.02);
packets.velocity = 0.8 * cos(0.8 * packets.sendTick * 0.02);
[delays, ~] = shipland.random.uniform(shipland.random.seedStream(9, 4), numel(packets.sendTick));
packets.arrivalTick = packets.sendTick + ceil(40 * delays);
finalTick = max(packets.arrivalTick);
noBuffer = inf;
late = shipland.nav.estimateDeck('filterAtTimestamp', packets, finalTick, tables, model, ...
    noiseSd, noBuffer);
inOrder = packets;
inOrder.arrivalTick(:) = finalTick;
ordered = shipland.nav.estimateDeck('filterAtTimestamp', inOrder, finalTick, tables, model, ...
    noiseSd, noBuffer);
assert(abs(late.position - ordered.position) < 1e-9 && ...
    abs(late.velocity - ordered.velocity) < 1e-9, 'out-of-order packets changed the estimate');

instant = packets;
instant.arrivalTick = packets.sendTick;
queries = (0:1500)';
atTimestamp = shipland.nav.estimateDeck('filterAtTimestamp', instant, queries, tables, model, ...
    noiseSd, noBuffer);
onArrival = shipland.nav.estimateDeck('filterOnArrival', instant, queries, tables, model, ...
    noiseSd, noBuffer);
assert(max(abs(atTimestamp.position - onArrival.position)) < 1e-12, ...
    'with no delay the two filters should agree');
end
