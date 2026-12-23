function testParameterValidation()
%The default parameters pass, and each out-of-range value is rejected with a message naming it.
p = shipland.defaultParameters();
shipland.validateParameters(p);
cases = {
    'sea.significantWaveHeight_m', 0
    'sea.peakEnhancement', 0.5
    'sea.spreadingExponent', 0
    'sea.frequencySlices', 12.5
    'sea.directionsPerSlice', 0
    'sea.seed', -1
    'sea.omittedEnergyFraction', 0.2
    'ship.speed_mps', -1
    'ship.rollDampingRatio', 1.2
    'ship.landingSpotOffset_m', [1, 2, 3]
    'study.spectrumSegment_s', 2000
    'study.sliceCounts', [200, 5]
};
for k = 1:size(cases, 1)
    path = strsplit(cases{k, 1}, '.');
    bad = p;
    bad.(path{1}).(path{2}) = cases{k, 2};
    try
        shipland.validateParameters(bad);
        rejected = false;
    catch caught
        rejected = strcmp(caught.identifier, 'shipland:badParameter') && ~isempty(strfind(caught.message, path{2}));
    end
    assert(rejected, '%s = %s was not rejected with a message naming it', cases{k, 1}, mat2str(cases{k, 2}));
end
end
