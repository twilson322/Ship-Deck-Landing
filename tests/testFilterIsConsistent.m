function testFilterIsConsistent()
%On a deck that moves exactly as the filter's model says, with sensor noise, latency, loss and
%outages, the filter's own variance matches its actual squared error: their ratio averages 1 within
%10%. This checks the filter's arithmetic, separately from how well the model fits the real deck.
parameters = shipland.defaultParameters();
parameters.navigation.modeCount = 4;
spectra = shipland.nav.deckSpectra(parameters);
model = shipland.nav.fitDeckModel(spectra.frequency_radps, spectra.height_m2spr, parameters);
step = 0.02;
steps = 15000;
tables = shipland.nav.transitionTables(model, step, 500);
transition = tables.transition(:, :, 2);
noiseRoot = symmetricRoot(tables.noise(:, :, 2));
[stateNoise, state] = shipland.random.normal(shipland.random.seedStream(5, 4), ...
    size(model.A, 1) * steps);
stateNoise = reshape(stateNoise, size(model.A, 1), steps);
truth = symmetricRoot(model.stationaryCovariance) * shipland.random.normal(state, size(model.A, 1));
height = zeros(steps, 1);
rise = zeros(steps, 1);
for k = 1:steps
    truth = transition * truth + noiseRoot * stateNoise(:, k);
    height(k) = model.positionRow * truth;
    rise(k) = model.velocityRow * truth;
end
noiseSd = [0.02, 0.02];
packets.sendTick = (5:5:steps - 1)';
[sensorNoise, ~] = shipland.random.normal(shipland.random.seedStream(5, 3), ...
    2 * numel(packets.sendTick));
packets.position = height(packets.sendTick + 1) + noiseSd(1) * sensorNoise(1:2:end);
packets.velocity = rise(packets.sendTick + 1) + noiseSd(2) * sensorNoise(2:2:end);
packets.arrivalTick = ceil(shipland.nav.linkArrivals(packets.sendTick * step, parameters, 5) / ...
    step - 1e-9);
queries = (500:steps - 1)';
estimate = shipland.nav.estimateDeck('filterAtTimestamp', packets, queries, tables, model, ...
    noiseSd, 50);
ratio = mean((estimate.position - height(queries + 1)).^2 ./ estimate.variance);
assert(abs(ratio - 1) < 0.1, 'filter variance does not match its error (ratio %.2f)', ratio);
end

function root = symmetricRoot(covariance)
% Modes the fit left at zero weight make these covariances singular, so Cholesky does not apply.
[vectors, values] = eig((covariance + covariance') / 2);
root = vectors * sqrt(max(values, 0));
end
