function study = seaStudy(p)
%SEASTUDY Checks the synthesized sea and ship motion against the spectrum they were built from.
%   Runs p.study.seedCount independent seas, each recorded for p.study.recordDuration_s seconds, and
%   keeps: the variance of every quantity in every record, how often and how fast the landing spot
%   rises faster than the touchdown limit, the seed-averaged spectra, one example record for plotting,
%   and the repeat test of an evenly spaced sea next to a randomly spaced one.
study.parameters = p;
study.prediction = shipland.analysis.spectralPrediction(p);
peak = 2 * pi / p.sea.peakPeriod_s;
study.peakFrequency_radps = peak;
[study.bandLow_radps, study.bandHigh_radps] = shipland.sea.synthesisBand(p);

study.targetFrequency_radps = linspace(0.2, 3, 561)';
study.targetSpectrum_m2spr = shipland.sea.jonswapSpectrum(study.targetFrequency_radps, p);

t = 0:1 / p.study.sampleRate_Hz:p.study.recordDuration_s;
names = {'waveElevation_m', 'heave_m', 'roll_rad', 'pitch_rad', 'spotVertical_m', 'spotVerticalVelocity_mps', 'spotLateral_m'};
seeds = (1:p.study.seedCount)';
variances = zeros(numel(seeds), numel(names));
risingTooFast = zeros(numel(seeds), 1);
fastestRise = zeros(numel(seeds), 1);
for k = 1:numel(seeds)
    seedParameters = p;
    seedParameters.sea.seed = seeds(k);
    sea = shipland.sea.synthesizeSea(seedParameters);
    motion = shipland.ship.shipMotion(sea, seedParameters);
    deck = shipland.ship.deckMotion(motion, t, seedParameters);
    fixedPoint = shipland.sea.waveElevation(sea, t);
    onBoard = shipland.sea.waveElevation(sea, t, motion.encounter_radps);
    variances(k, :) = [var(fixedPoint), var(deck.heave_m), var(deck.roll_rad), var(deck.pitch_rad), ...
                       var(deck.spotPosition_m(3, :)), var(deck.spotVelocity_mps(3, :)), var(deck.spotPosition_m(2, :))];
    riseSpeed = -deck.spotVelocity_mps(3, :);
    risingTooFast(k) = mean(riseSpeed > p.landing.touchdownSinkRateLimit_mps);
    fastestRise(k) = max(riseSpeed);

    [spectrumFrequency, fixedSpectrum] = shipland.analysis.powerSpectrum(fixedPoint, p.study.sampleRate_Hz, p.study.spectrumSegment_s);
    [~, onBoardSpectrum] = shipland.analysis.powerSpectrum(onBoard, p.study.sampleRate_Hz, p.study.spectrumSegment_s);
    if k == 1
        study.spectrumFrequency_radps = spectrumFrequency;
        study.meanFixedSpectrum_m2spr = zeros(size(fixedSpectrum));
        study.meanOnBoardSpectrum_m2spr = zeros(size(onBoardSpectrum));
        study.example = exampleRecord(seedParameters, sea, motion, fixedPoint, fixedSpectrum, onBoardSpectrum);
    end
    study.meanFixedSpectrum_m2spr = study.meanFixedSpectrum_m2spr + fixedSpectrum / numel(seeds);
    study.meanOnBoardSpectrum_m2spr = study.meanOnBoardSpectrum_m2spr + onBoardSpectrum / numel(seeds);
    fprintf('sea seed %3d: Hs %.2f m, deck spot vertical RMS %.2f m\n', seeds(k), 4 * sqrt(variances(k, 1)), sqrt(variances(k, 5)));
end
study.seeds = seeds;
study.quantities = names;
study.variances = variances;
study.fractionRisingFasterThanLimit = risingTooFast;
study.fastestRise_mps = fastestRise;
study.predictedVariances = cellfun(@(name) study.prediction.(name)^2, names);
study.predictedRecordSpread = cellfun(@(name) study.prediction.recordSpread.(name), names);

study.measuredPeak_radps = shipland.analysis.spectrumPeak(study.spectrumFrequency_radps, study.meanFixedSpectrum_m2spr);
study.measuredOnBoardPeak_radps = shipland.analysis.spectrumPeak(study.spectrumFrequency_radps, study.meanOnBoardSpectrum_m2spr);
target = shipland.sea.jonswapSpectrum(study.spectrumFrequency_radps, p);
compared = target >= p.study.spectrumComparisonFloor * max(target);
study.largestSpectrumDifference = max(abs(study.meanFixedSpectrum_m2spr(compared) ./ target(compared) - 1));
study.repetition = repetitionComparison(p);
end

function example = exampleRecord(p, sea, motion, fixedPoint, fixedSpectrum, onBoardSpectrum)
example.significantWaveHeight_m = 4 * std(fixedPoint);
example.fixedSpectrum_m2spr = fixedSpectrum;
example.onBoardSpectrum_m2spr = onBoardSpectrum;
example.componentFrequency_radps = sea.frequency_radps;
example.componentAmplitude_m = sea.amplitude_m;
example.time_s = (0:0.1:p.study.excerptDuration_s)';
deck = shipland.ship.deckMotion(motion, example.time_s, p);
example.spotVertical_m = deck.spotPosition_m(3, :)' - p.ship.landingSpotOffset_m(3);
example.spotVerticalVelocity_mps = deck.spotVelocity_mps(3, :)';
example.heave_m = deck.heave_m';
example.roll_rad = deck.roll_rad';
example.pitch_rad = deck.pitch_rad';
end

function repetition = repetitionComparison(p)
% Evenly spaced components bring every wave group back after 2 pi / slice width seconds. The match
% between the sea's envelope now and one lag later shows the repeat; the randomly spaced sea built
% from the same seed shows none.
even = shipland.sea.synthesizeSea(p, 'evenSpacing');
random = shipland.sea.synthesizeSea(p);
repetition.period_s = 2 * pi / even.sliceWidth_radps;
step = 1 / p.study.sampleRate_Hz;
t = 0:step:2.5 * repetition.period_s;
maxLag = round(1.25 * repetition.period_s / step);
repetition.lag_s = (0:maxLag)' * step;
repetition.evenMatch = envelopeMatch(even, t, maxLag);
repetition.randomMatch = envelopeMatch(random, t, maxLag);
% The surface itself does not repeat: slice centers are not whole multiples of the slice width, so
% after one period every component has turned by the same phase.
periodSamples = round(repetition.period_s / step);
surface = shipland.sea.waveElevation(even, t);
repetition.evenSurfaceCorrelationAtPeriod = corrcoefValue(surface(1:end - periodSamples), surface(periodSamples + 1:end));
end

function value = corrcoefValue(a, b)
matrix = corrcoef(a, b);
value = matrix(1, 2);
end

function match = envelopeMatch(sea, t, maxLag)
% Magnitude of the correlation of the complex wave signal with itself, normalized by the number of
% overlapping samples at each lag: 1 means the wave groups line up exactly.
z = shipland.sea.sumOfSinusoids(sea.amplitude_m .* exp(1i * sea.phase_rad), sea.frequency_radps, t).';
n = numel(z);
transform = fft(z, 2^nextpow2(2 * n));
raw = ifft(abs(transform).^2);
overlap = (n:-1:n - maxLag)';
match = abs(raw(1:maxLag + 1) ./ overlap) / (real(raw(1)) / n);
end
