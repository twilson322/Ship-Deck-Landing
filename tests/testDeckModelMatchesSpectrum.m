function testDeckModelMatchesSpectrum()
%The oscillator-bank deck models carry the variance of the deck height and side-to-side spectra and
%of their rates within 5%, and their stationary covariance is unchanged by one exact discrete step,
%which checks the Van Loan discretization and the stationary-variance formula together.
parameters = shipland.defaultParameters();
spectra = shipland.nav.deckSpectra(parameters);
width = spectra.frequency_radps(2) - spectra.frequency_radps(1);
for name = {'height_m2spr', 'lateral_m2spr'}
    density = spectra.(name{1});
    model = shipland.nav.fitDeckModel(spectra.frequency_radps, density, parameters);
    position = model.positionRow * model.stationaryCovariance * model.positionRow';
    velocity = model.velocityRow * model.stationaryCovariance * model.velocityRow';
    assert(abs(position / (sum(density) * width) - 1) < 0.05, '%s model variance is off', name{1});
    assert(abs(velocity / (sum(spectra.frequency_radps.^2 .* density) * width) - 1) < 0.05, ...
        '%s model rate variance is off', name{1});
    tables = shipland.nav.transitionTables(model, 0.02, 1);
    transition = tables.transition(:, :, 2);
    residual = transition * model.stationaryCovariance * transition' + tables.noise(:, :, 2) - ...
        model.stationaryCovariance;
    assert(norm(residual) < 1e-8 * norm(model.stationaryCovariance), ...
        '%s discrete model does not keep its stationary covariance', name{1});
end
end
