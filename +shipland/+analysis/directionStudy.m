function study = directionStudy(p)
%DIRECTIONSTUDY How many directions each frequency slice needs. Roll responds strongly to waves from
%   some directions and barely to others, so with too few directions per slice each seed's roll depends
%   on where a handful of components happened to point. For each count in p.study.directionCounts it
%   computes, over p.study.directionSeedCount seas, the long-run variance of each motion, which a seed
%   keeps however long it is recorded, and its scatter between seeds. That scatter adds to the scatter
%   any 30-minute record has, so it should be well below the record scatter of an ideal sea.
prediction = shipland.analysis.spectralPrediction(p);
names = {'heave_m', 'roll_rad', 'pitch_rad', 'spotVertical_m'};
counts = p.study.directionCounts(:);
study.directionCounts = counts;
study.quantities = names;
study.longRunScatter = zeros(numel(counts), numel(names));
study.meanVarianceRatio = zeros(numel(counts), numel(names));
study.idealRecordScatter = cellfun(@(name) prediction.recordSpread.(name), names);
r = p.ship.landingSpotOffset_m;
for c = 1:numel(counts)
    ratios = zeros(p.study.directionSeedCount, numel(names));
    for seed = 1:p.study.directionSeedCount
        q = p;
        q.sea.directionsPerSlice = counts(c);
        q.sea.seed = seed;
        motion = shipland.ship.shipMotion(shipland.sea.synthesizeSea(q), q);
        spot = motion.heave_m - r(1) * motion.pitch_rad + r(2) * motion.roll_rad;
        longRun = [sum(abs(motion.heave_m).^2), sum(abs(motion.roll_rad).^2), sum(abs(motion.pitch_rad).^2), sum(abs(spot).^2)] / 2;
        ratios(seed, :) = longRun ./ cellfun(@(name) prediction.(name)^2, names);
    end
    study.longRunScatter(c, :) = std(ratios);
    study.meanVarianceRatio(c, :) = mean(ratios);
    fprintf('%2d directions per slice: long-run roll variance scatter %.3f (ideal 30-minute record %.3f)\n', counts(c), study.longRunScatter(c, 2), study.idealRecordScatter(2));
end
end
