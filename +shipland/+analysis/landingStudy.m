function study = landingStudy(parameters)
%LANDINGSTUDY Full flights to the deck under each landing strategy, in the same seas and gusts.
%   Every strategy flies the same parameters.landingStudy.seedCount *
%   parameters.landingStudy.landingsPerSea landings. The complete strategy is also repeated at each
%   height in parameters.landingStudy.levelHeightSweep_m, on the first
%   parameters.landingStudy.sweepSeedCount seas. Histories of a few landings are kept for the page.
landingStudyParameters = parameters.landingStudy;
start_s = landingStudyParameters.firstStart_s + ...
    landingStudyParameters.startSpacing_s * (0:landingStudyParameters.landingsPerSea - 1);
strategies = shipland.analysis.landingStrategies();
names = fieldnames(strategies);
flights = cell(numel(names), landingStudyParameters.seedCount);
sweep = cell(numel(landingStudyParameters.levelHeightSweep_m), ...
    landingStudyParameters.sweepSeedCount);
for seed = 1:landingStudyParameters.seedCount
    data = shipland.aircraft.landingData(parameters, seed);
    for nameIndex = 1:numel(names)
        flights{nameIndex, seed} = shipland.aircraft.flyLandings(data, start_s, ...
            strategies.(names{nameIndex}), parameters, seed);
    end
    if seed <= landingStudyParameters.sweepSeedCount
        for levelHeightIndex = 1:numel(landingStudyParameters.levelHeightSweep_m)
            variant = parameters;
            variant.guidance.levelHeight_m = ...
                landingStudyParameters.levelHeightSweep_m(levelHeightIndex);
            sweep{levelHeightIndex, seed} = shipland.aircraft.flyLandings(data, start_s, ...
                strategies.complete, variant, seed);
        end
    end
    fprintf('landing seed %2d: %d of %d inside the limits\n', seed, ...
        sum(flights{end, seed}.inLimits), landingStudyParameters.landingsPerSea);
end
study.parameters = parameters;
study.names = names;
for nameIndex = 1:numel(names)
    study.flights.(names{nameIndex}) = joinFlights(flights(nameIndex, :));
end
for levelHeightIndex = 1:numel(landingStudyParameters.levelHeightSweep_m)
    study.levelSweep(levelHeightIndex) = joinFlights(sweep(levelHeightIndex, :));
end
end

function all = joinFlights(parts)
fields = {'landed', 'inLimits', 'duration_s', 'closingSpeed_mps', 'offset_m', ...
    'slidingSpeed_mps', 'tilt_rad', 'aborts'};
for field = fields
    values = cellfun(@(part) part.(field{1}), parts, 'UniformOutput', false);
    all.(field{1}) = [values{:}];
end
end
