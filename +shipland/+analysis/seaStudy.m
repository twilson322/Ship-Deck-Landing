function study = seaStudy(parameters)
%SEASTUDY Checks the synthesized sea and ship motion against the spectrum they were built from. Runs
%   parameters.study.seedCount independent seas, each recorded for parameters.study.recordDuration_s
%   seconds, and keeps: the variance of every quantity in every record, how often and how fast the
%   landing spot rises faster than the touchdown limit, the seed-averaged spectra, one example
%   record for plotting, and the repeat test of an evenly spaced sea next to a randomly spaced one.
study.parameters = parameters;
study.prediction = shipland.analysis.spectralPrediction(parameters);
peak = 2 * pi / parameters.sea.peakPeriod_s;
study.peakFrequency_radps = peak;
[study.bandLow_radps, study.bandHigh_radps] = shipland.sea.synthesisBand(parameters);

study.targetFrequency_radps = linspace(0.2, 3, 561)';
study.targetSpectrum_m2spr = shipland.sea.jonswapSpectrum(study.targetFrequency_radps, parameters);

time = 0:1 / parameters.study.sampleRate_Hz:parameters.study.recordDuration_s;
names = {'waveElevation_m', 'heave_m', 'roll_rad', 'pitch_rad', 'spotVertical_m', ...
    'spotVerticalVelocity_mps', 'spotLateral_m'};
seeds = (1:parameters.study.seedCount)';
variances = zeros(numel(seeds), numel(names));
risingTooFast = zeros(numel(seeds), 1);
fastestRise = zeros(numel(seeds), 1);
for seedIndex = 1:numel(seeds)
    seedParameters = parameters;
    seedParameters.sea.seed = seeds(seedIndex);
    sea = shipland.sea.synthesizeSea(seedParameters);
    motion = shipland.ship.shipMotion(sea, seedParameters);
    deck = shipland.ship.deckMotion(motion, time, seedParameters);
    fixedPoint = shipland.sea.waveElevation(sea, time);
    onBoard = shipland.sea.waveElevation(sea, time, motion.encounter_radps);
    variances(seedIndex, :) = [var(fixedPoint), var(deck.heave_m), var(deck.roll_rad), ...
        var(deck.pitch_rad), ...
                       var(deck.spotPosition_m(3, :)), var(deck.spotVelocity_mps(3, :)), ...
                           var(deck.spotPosition_m(2, :))];
    riseSpeed = -deck.spotVelocity_mps(3, :);
    risingTooFast(seedIndex) = mean(riseSpeed > parameters.landing.touchdownSinkRateLimit_mps);
    fastestRise(seedIndex) = max(riseSpeed);

    [spectrumFrequency, fixedSpectrum] = shipland.analysis.powerSpectrum(fixedPoint, ...
        parameters.study.sampleRate_Hz, parameters.study.spectrumSegment_s);
    [~, onBoardSpectrum] = shipland.analysis.powerSpectrum(onBoard, ...
        parameters.study.sampleRate_Hz, parameters.study.spectrumSegment_s);
    if seedIndex == 1
        study.spectrumFrequency_radps = spectrumFrequency;
        study.meanFixedSpectrum_m2spr = zeros(size(fixedSpectrum));
        study.meanOnBoardSpectrum_m2spr = zeros(size(onBoardSpectrum));
        study.example = exampleRecord(seedParameters, sea, motion, fixedPoint, fixedSpectrum, ...
            onBoardSpectrum);
    end
    study.meanFixedSpectrum_m2spr = study.meanFixedSpectrum_m2spr + fixedSpectrum / numel(seeds);
    study.meanOnBoardSpectrum_m2spr = study.meanOnBoardSpectrum_m2spr + ...
        onBoardSpectrum / numel(seeds);
    fprintf('sea seed %3d: Hs %.2f m, deck spot vertical RMS %.2f m\n', seeds(seedIndex), ...
        4 * sqrt(variances(seedIndex, 1)), sqrt(variances(seedIndex, 5)));
end
study.seeds = seeds;
study.quantities = names;
study.variances = variances;
study.fractionRisingFasterThanLimit = risingTooFast;
study.fastestRise_mps = fastestRise;
study.predictedVariances = cellfun(@(name) study.prediction.(name)^2, names);
study.predictedRecordSpread = cellfun(@(name) study.prediction.recordSpread.(name), names);

study.measuredPeak_radps = shipland.analysis.spectrumPeak(study.spectrumFrequency_radps, ...
    study.meanFixedSpectrum_m2spr);
study.measuredOnBoardPeak_radps = shipland.analysis.spectrumPeak(study.spectrumFrequency_radps, ...
    study.meanOnBoardSpectrum_m2spr);
target = shipland.sea.jonswapSpectrum(study.spectrumFrequency_radps, parameters);
compared = target >= parameters.study.spectrumComparisonFloor * max(target);
study.largestSpectrumDifference = max(abs(study.meanFixedSpectrum_m2spr(compared) ./ ...
    target(compared) - 1));
study.repetition = repetitionComparison(parameters);
end

function example = exampleRecord(parameters, sea, motion, fixedPoint, fixedSpectrum, ...
    onBoardSpectrum)
example.significantWaveHeight_m = 4 * std(fixedPoint);
example.fixedSpectrum_m2spr = fixedSpectrum;
example.onBoardSpectrum_m2spr = onBoardSpectrum;
example.componentFrequency_radps = sea.frequency_radps;
example.componentAmplitude_m = sea.amplitude_m;
example.time_s = (0:0.1:parameters.study.excerptDuration_s)';
deck = shipland.ship.deckMotion(motion, example.time_s, parameters);
example.spotVertical_m = deck.spotPosition_m(3, :)' - parameters.ship.landingSpotOffset_m(3);
example.spotVerticalVelocity_mps = deck.spotVelocity_mps(3, :)';
example.heave_m = deck.heave_m';
example.roll_rad = deck.roll_rad';
example.pitch_rad = deck.pitch_rad';
end

function repetition = repetitionComparison(parameters)
% Evenly spaced components bring every wave group back after 2 pi / slice width seconds. The match
% between the sea's envelope now and one lag later shows the repeat; the randomly spaced sea built
% from the same seed shows none.
even = shipland.sea.synthesizeSea(parameters, 'evenSpacing');
random = shipland.sea.synthesizeSea(parameters);
repetition.period_s = 2 * pi / even.sliceWidth_radps;
step = 1 / parameters.study.sampleRate_Hz;
time = 0:step:2.5 * repetition.period_s;
maxLag = round(1.25 * repetition.period_s / step);
repetition.lag_s = (0:maxLag)' * step;
repetition.evenMatch = envelopeMatch(even, time, maxLag);
repetition.randomMatch = envelopeMatch(random, time, maxLag);
% The surface itself does not repeat: slice centers are not whole multiples of the slice width, so
% after one period every component has turned by the same phase.
periodSamples = round(repetition.period_s / step);
surface = shipland.sea.waveElevation(even, time);
repetition.evenSurfaceCorrelationAtPeriod = corrcoefValue(surface(1:end - periodSamples), ...
    surface(periodSamples + 1:end));
end

function value = corrcoefValue(first, second)
matrix = corrcoef(first, second);
value = matrix(1, 2);
end

function match = envelopeMatch(sea, time, maxLag)
% Magnitude of the correlation of the complex wave signal with itself, normalized by the number of
% overlapping samples at each lag: 1 means the wave groups line up exactly.
envelope = shipland.sea.sumOfSinusoids(sea.amplitude_m .* exp(1i * sea.phase_rad), ...
    sea.frequency_radps, time).';
n = numel(envelope);
transform = fft(envelope, 2^nextpow2(2 * n));
raw = ifft(abs(transform).^2);
overlap = (n:-1:n - maxLag)';
match = abs(raw(1:maxLag + 1) ./ overlap) / (real(raw(1)) / n);
end
