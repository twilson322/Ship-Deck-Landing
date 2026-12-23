function study = landingStudy(p)
%LANDINGSTUDY Full flights to the deck under each landing strategy, in the same seas and gusts.
%   Every strategy flies the same p.landingStudy.seedCount * p.landingStudy.landingsPerSea landings.
%   The complete strategy is also repeated at each height in p.landingStudy.levelHeightSweep_m, on the
%   first p.landingStudy.sweepSeedCount seas. Histories of a few landings are kept for the page.
s = p.landingStudy;
start_s = s.firstStart_s + s.startSpacing_s * (0:s.landingsPerSea - 1);
strategies = shipland.analysis.landingStrategies();
names = fieldnames(strategies);
flights = cell(numel(names), s.seedCount);
sweep = cell(numel(s.levelHeightSweep_m), s.sweepSeedCount);
for seed = 1:s.seedCount
    data = shipland.aircraft.landingData(p, seed);
    for k = 1:numel(names)
        flights{k, seed} = shipland.aircraft.flyLandings(data, start_s, strategies.(names{k}), p, seed);
    end
    if seed <= s.sweepSeedCount
        for k = 1:numel(s.levelHeightSweep_m)
            q = p;
            q.guidance.levelHeight_m = s.levelHeightSweep_m(k);
            sweep{k, seed} = shipland.aircraft.flyLandings(data, start_s, strategies.complete, q, seed);
        end
    end
    fprintf('landing seed %2d: %d of %d inside the limits\n', seed, sum(flights{end, seed}.inLimits), s.landingsPerSea);
end
study.parameters = p;
study.names = names;
for k = 1:numel(names)
    study.flights.(names{k}) = joinFlights(flights(k, :));
end
for k = 1:numel(s.levelHeightSweep_m)
    study.levelSweep(k) = joinFlights(sweep(k, :));
end
end

function all = joinFlights(parts)
fields = {'landed', 'inLimits', 'duration_s', 'closingSpeed_mps', 'offset_m', 'slidingSpeed_mps', 'tilt_rad', 'aborts'};
for f = fields
    values = cellfun(@(r) r.(f{1}), parts, 'UniformOutput', false);
    all.(f{1}) = [values{:}];
end
end
