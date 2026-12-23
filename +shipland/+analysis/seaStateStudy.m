function study = seaStateStudy(parameters)
%SEASTATESTUDY The complete strategy and the one without prediction, in calmer and heavier seas.
%   The peak period grows with the square root of the wave height, which keeps the waves' steepness.
%   The wind stays as set in parameters.wind.
landingStudy = parameters.landingStudy;
start_s = landingStudy.firstStart_s + landingStudy.startSpacing_s * ...
    (0:landingStudy.landingsPerSea - 1);
strategies = shipland.analysis.landingStrategies();
compared = {'followLevel', 'complete'};
counts = zeros(numel(landingStudy.waveHeightSweep_m), numel(compared));
aborts = zeros(numel(landingStudy.waveHeightSweep_m), 1);
notLanded = zeros(numel(landingStudy.waveHeightSweep_m), 1);
duration = cell(numel(landingStudy.waveHeightSweep_m), 1);
for waveHeightIndex = 1:numel(landingStudy.waveHeightSweep_m)
    variant = parameters;
    variant.sea.significantWaveHeight_m = landingStudy.waveHeightSweep_m(waveHeightIndex);
    variant.sea.peakPeriod_s = parameters.sea.peakPeriod_s * ...
        sqrt(landingStudy.waveHeightSweep_m(waveHeightIndex) / ...
        parameters.sea.significantWaveHeight_m);
    for seed = 1:landingStudy.sweepSeedCount
        data = shipland.aircraft.landingData(variant, seed);
        for comparedIndex = 1:numel(compared)
            flights = shipland.aircraft.flyLandings(data, start_s, ...
                strategies.(compared{comparedIndex}), variant, seed);
            counts(waveHeightIndex, comparedIndex) = counts(waveHeightIndex, comparedIndex) + ...
                sum(flights.inLimits);
        end
        aborts(waveHeightIndex) = aborts(waveHeightIndex) + sum(flights.aborts);
        notLanded(waveHeightIndex) = notLanded(waveHeightIndex) + sum(~flights.landed);
        duration{waveHeightIndex} = [duration{waveHeightIndex}, flights.duration_s(flights.landed)];
    end
    fprintf('wave height %.2f m: %s inside the limits\n', ...
        landingStudy.waveHeightSweep_m(waveHeightIndex), mat2str(counts(waveHeightIndex, :)));
end
study.parameters = parameters;
study.waveHeight_m = landingStudy.waveHeightSweep_m;
study.compared = compared;
study.flightsPerHeight = landingStudy.sweepSeedCount * landingStudy.landingsPerSea;
study.inLimits = counts;
study.aborts = aborts;
study.notLanded = notLanded;
study.medianDuration_s = cellfun(@median, duration);
end
