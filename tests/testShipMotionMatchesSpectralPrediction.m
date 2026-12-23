function testShipMotionMatchesSpectralPrediction()
%Over 20 thirty-minute records, the variance of heave, roll, pitch and the landing spot's vertical
%position and velocity matches the continuous-spectrum prediction within three standard errors.
%The standard error comes from the record-to-record spread of an ideal Gaussian sea, widened by 20%
%for the small excess that 2,000 components leave (results/study_components.mat).
parameters = shipland.defaultParameters();
seeds = 1:20;
prediction = shipland.analysis.spectralPrediction(parameters);
names = {'heave_m', 'roll_rad', 'pitch_rad', 'spotVertical_m', 'spotVerticalVelocity_mps'};
time = 0:1 / parameters.study.sampleRate_Hz:parameters.study.recordDuration_s;
ratios = zeros(numel(seeds), numel(names));
for seed = seeds
    parameters.sea.seed = seed;
    sea = shipland.sea.synthesizeSea(parameters);
    motion = shipland.ship.shipMotion(sea, parameters);
    deck = shipland.ship.deckMotion(motion, time, parameters);
    measured = [var(deck.heave_m), var(deck.roll_rad), var(deck.pitch_rad), ...
        var(deck.spotPosition_m(3, :)), var(deck.spotVelocity_mps(3, :))];
    ratios(seed, :) = measured ./ cellfun(@(name) prediction.(name)^2, names);
end
for nameIndex = 1:numel(names)
    allowed = 3 * 1.2 * prediction.recordSpread.(names{nameIndex}) / sqrt(numel(seeds));
    assert(abs(mean(ratios(:, nameIndex)) - 1) < allowed, ...
        '%s variance is off by %.1f%% (allowed %.1f%%)', ...
        names{nameIndex}, 100 * (mean(ratios(:, nameIndex)) - 1), 100 * allowed);
end
end
