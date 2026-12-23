function study = componentCountStudy(parameters)
%COMPONENTCOUNTSTUDY How many frequency slices a sea needs for its 30-minute records to vary like
%   those of a real (Gaussian) sea. It uses a long-crested sea with one component per slice, so it
%   measures frequency resolution alone. For each count in parameters.study.sliceCounts it records
%   the wave height at a fixed point and the ship's roll over parameters.study.seedCount seas, and
%   compares the record-to-record spread of their variance with the spread predicted for an ideal
%   Gaussian sea. Too few components make every seed a slightly different sea state, so records vary
%   more than they should. The same is measured for a sea with fixed component amplitudes, which
%   varies too little.
parameters.sea.spreadingExponent = Inf;
parameters.sea.directionsPerSlice = 1;
prediction = shipland.analysis.spectralPrediction(parameters);
counts = parameters.study.sliceCounts(:);
time = 0:1 / parameters.study.sampleRate_Hz:parameters.study.recordDuration_s;
study.sliceCounts = counts;
study.sliceWidth_radps = zeros(size(counts));
study.meanVarianceRatio = zeros(numel(counts), 2);
study.spreadRatio = zeros(numel(counts), 2);
study.fixedAmplitudeSpreadRatio = zeros(numel(counts), 2);
study.quantities = {'waveElevation_m', 'roll_rad'};
idealSpread = [prediction.recordSpread.waveElevation_m, prediction.recordSpread.roll_rad];
predictedVariance = [prediction.waveElevation_m^2, prediction.roll_rad^2];
for generator = 1:numel(counts)
    ratios = zeros(parameters.study.seedCount, 2);
    fixedRatios = zeros(parameters.study.seedCount, 2);
    for seed = 1:parameters.study.seedCount
        variant = parameters;
        variant.sea.frequencySlices = counts(generator);
        variant.sea.seed = seed;
        ratios(seed, :) = recordVariances(shipland.sea.synthesizeSea(variant), variant, time) ./ ...
            predictedVariance;
        fixedRatios(seed, ...
            :) = recordVariances(shipland.sea.synthesizeSea(variant, 'fixedAmplitudes'), ...
            variant, time) ./ predictedVariance;
    end
    study.sliceWidth_radps(generator) = sliceWidth(variant);
    study.meanVarianceRatio(generator, :) = mean(ratios);
    study.spreadRatio(generator, :) = std(ratios) ./ idealSpread;
    study.fixedAmplitudeSpreadRatio(generator, :) = std(fixedRatios) ./ idealSpread;
    fprintf(['%5d components: record spread %.2f (waves) and %.2f (roll) times that of a ' ...
        'Gaussian sea; fixed amplitudes %.2f and %.2f\n'], ...
        counts(generator), study.spreadRatio(generator, :), ...
            study.fixedAmplitudeSpreadRatio(generator, :));
end
study.recordFrequencyResolution_radps = 2 * pi / parameters.study.recordDuration_s;
end

function variances = recordVariances(sea, parameters, time)
motion = shipland.ship.shipMotion(sea, parameters);
roll = real(shipland.sea.sumOfSinusoids(motion.roll_rad, motion.encounter_radps, time));
variances = [var(shipland.sea.waveElevation(sea, time)), var(roll)];
end

function width = sliceWidth(parameters)
[low, high] = shipland.sea.synthesisBand(parameters);
width = (high - low) / parameters.sea.frequencySlices;
end
