function study = seaStateStudy(p)
%SEASTATESTUDY The complete strategy and the one without prediction, in calmer and heavier seas.
%   The peak period grows with the square root of the wave height, which keeps the waves' steepness.
%   The wind stays as set in p.wind.
s = p.landingStudy;
start_s = s.firstStart_s + s.startSpacing_s * (0:s.landingsPerSea - 1);
strategies = shipland.analysis.landingStrategies();
compared = {'followLevel', 'complete'};
counts = zeros(numel(s.waveHeightSweep_m), numel(compared));
aborts = zeros(numel(s.waveHeightSweep_m), 1);
notLanded = zeros(numel(s.waveHeightSweep_m), 1);
duration = cell(numel(s.waveHeightSweep_m), 1);
for h = 1:numel(s.waveHeightSweep_m)
    q = p;
    q.sea.significantWaveHeight_m = s.waveHeightSweep_m(h);
    q.sea.peakPeriod_s = p.sea.peakPeriod_s * sqrt(s.waveHeightSweep_m(h) / p.sea.significantWaveHeight_m);
    for seed = 1:s.sweepSeedCount
        data = shipland.aircraft.landingData(q, seed);
        for k = 1:numel(compared)
            r = shipland.aircraft.flyLandings(data, start_s, strategies.(compared{k}), q, seed);
            counts(h, k) = counts(h, k) + sum(r.inLimits);
        end
        aborts(h) = aborts(h) + sum(r.aborts);
        notLanded(h) = notLanded(h) + sum(~r.landed);
        duration{h} = [duration{h}, r.duration_s(r.landed)];
    end
    fprintf('wave height %.2f m: %s inside the limits\n', s.waveHeightSweep_m(h), mat2str(counts(h, :)));
end
study.parameters = p;
study.waveHeight_m = s.waveHeightSweep_m;
study.compared = compared;
study.flightsPerHeight = s.sweepSeedCount * s.landingsPerSea;
study.inLimits = counts;
study.aborts = aborts;
study.notLanded = notLanded;
study.medianDuration_s = cellfun(@median, duration);
end
