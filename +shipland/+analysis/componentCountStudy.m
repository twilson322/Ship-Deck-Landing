function study = componentCountStudy(p)
%COMPONENTCOUNTSTUDY How many frequency slices a sea needs for its 30-minute records to vary like those
%   of a real (Gaussian) sea. It uses a long-crested sea with one component per slice, so it measures
%   frequency resolution alone. For each count in p.study.sliceCounts it records the wave height at a
%   fixed point and the ship's roll over p.study.seedCount seas, and compares the record-to-record spread
%   of their variance with the spread predicted for an ideal Gaussian sea. Too few components make
%   every seed a slightly different sea state, so records vary more than they should. The same is
%   measured for a sea with fixed component amplitudes, which varies too little.
p.sea.spreadingExponent = Inf;
p.sea.directionsPerSlice = 1;
prediction = shipland.analysis.spectralPrediction(p);
counts = p.study.sliceCounts(:);
t = 0:1 / p.study.sampleRate_Hz:p.study.recordDuration_s;
study.sliceCounts = counts;
study.sliceWidth_radps = zeros(size(counts));
study.meanVarianceRatio = zeros(numel(counts), 2);
study.spreadRatio = zeros(numel(counts), 2);
study.fixedAmplitudeSpreadRatio = zeros(numel(counts), 2);
study.quantities = {'waveElevation_m', 'roll_rad'};
idealSpread = [prediction.recordSpread.waveElevation_m, prediction.recordSpread.roll_rad];
predictedVariance = [prediction.waveElevation_m^2, prediction.roll_rad^2];
for c = 1:numel(counts)
    ratios = zeros(p.study.seedCount, 2);
    fixedRatios = zeros(p.study.seedCount, 2);
    for seed = 1:p.study.seedCount
        q = p;
        q.sea.frequencySlices = counts(c);
        q.sea.seed = seed;
        ratios(seed, :) = recordVariances(shipland.sea.synthesizeSea(q), q, t) ./ predictedVariance;
        fixedRatios(seed, :) = recordVariances(shipland.sea.synthesizeSea(q, 'fixedAmplitudes'), q, t) ./ predictedVariance;
    end
    study.sliceWidth_radps(c) = sliceWidth(q);
    study.meanVarianceRatio(c, :) = mean(ratios);
    study.spreadRatio(c, :) = std(ratios) ./ idealSpread;
    study.fixedAmplitudeSpreadRatio(c, :) = std(fixedRatios) ./ idealSpread;
    fprintf('%5d components: record spread %.2f (waves) and %.2f (roll) times that of a Gaussian sea; fixed amplitudes %.2f and %.2f\n', ...
        counts(c), study.spreadRatio(c, :), study.fixedAmplitudeSpreadRatio(c, :));
end
study.recordFrequencyResolution_radps = 2 * pi / p.study.recordDuration_s;
end

function variances = recordVariances(sea, p, t)
motion = shipland.ship.shipMotion(sea, p);
roll = real(shipland.sea.sumOfSinusoids(motion.roll_rad, motion.encounter_radps, t));
variances = [var(shipland.sea.waveElevation(sea, t)), var(roll)];
end

function width = sliceWidth(p)
[low, high] = shipland.sea.synthesisBand(p);
width = (high - low) / p.sea.frequencySlices;
end
