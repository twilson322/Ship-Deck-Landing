function validateParameters(p)
%VALIDATEPARAMETERS Stops with a message naming the first parameter that is out of range.

requirePositive(p.environment.gravity_mps2, 'environment.gravity_mps2');

requirePositive(p.sea.significantWaveHeight_m, 'sea.significantWaveHeight_m');
requirePositive(p.sea.peakPeriod_s, 'sea.peakPeriod_s');
require(p.sea.peakEnhancement >= 1, 'sea.peakEnhancement must be at least 1 (1 gives a Pierson-Moskowitz sea)');
requirePositive(p.sea.spectralWidthBelowPeak, 'sea.spectralWidthBelowPeak');
requirePositive(p.sea.spectralWidthAbovePeak, 'sea.spectralWidthAbovePeak');
require(isscalar(p.sea.spreadingExponent) && p.sea.spreadingExponent > 0, 'sea.spreadingExponent must be positive (Inf for a single wave direction)');
require(isWholeNumber(p.sea.frequencySlices) && p.sea.frequencySlices >= 10, 'sea.frequencySlices must be a whole number of at least 10');
require(isWholeNumber(p.sea.directionsPerSlice) && p.sea.directionsPerSlice >= 1, 'sea.directionsPerSlice must be a whole number of at least 1');
require(isWholeNumber(p.sea.seed) && p.sea.seed >= 0, 'sea.seed must be a whole number of 0 or more');
require(p.sea.omittedEnergyFraction > 0 && p.sea.omittedEnergyFraction < 0.05, 'sea.omittedEnergyFraction must be between 0 and 0.05');

require(p.ship.speed_mps >= 0, 'ship.speed_mps must not be negative');
require(isfinite(p.ship.waveHeading_rad), 'ship.waveHeading_rad must be finite');
requirePositive(p.ship.length_m, 'ship.length_m');
requirePositive(p.ship.beam_m, 'ship.beam_m');
axes = {'heave', 'roll', 'pitch'};
for k = 1:numel(axes)
    requirePositive(p.ship.([axes{k} 'NaturalFrequency_radps']), ['ship.' axes{k} 'NaturalFrequency_radps']);
    damping = p.ship.([axes{k} 'DampingRatio']);
    require(damping > 0 && damping < 1, sprintf('ship.%sDampingRatio must be between 0 and 1', axes{k}));
end
require(isequal(size(p.ship.landingSpotOffset_m), [3, 1]) && all(isfinite(p.ship.landingSpotOffset_m)), ...
    'ship.landingSpotOffset_m must be a finite 3-by-1 vector');

requirePositive(p.landing.touchdownSinkRateLimit_mps, 'landing.touchdownSinkRateLimit_mps');
requirePositive(p.landing.deckTiltLimit_rad, 'landing.deckTiltLimit_rad');
require(p.landing.descentSpeed_mps > 0 && p.landing.descentSpeed_mps < p.landing.touchdownSinkRateLimit_mps, ...
    'landing.descentSpeed_mps must be positive and below landing.touchdownSinkRateLimit_mps');
requirePositive(p.landing.descentDuration_s, 'landing.descentDuration_s');
require(p.landing.riseSpeedMargin_mps >= 0, 'landing.riseSpeedMargin_mps must not be negative');
require(p.landing.tiltMargin_rad >= 0 && p.landing.tiltMargin_rad < p.landing.deckTiltLimit_rad, 'landing.tiltMargin_rad must be between 0 and landing.deckTiltLimit_rad');
require(all(p.landing.marginSweep_mps >= 0), 'landing.marginSweep_mps must not be negative');
require(p.landing.allowedSuccessTarget > 0 && p.landing.allowedSuccessTarget < 1, 'landing.allowedSuccessTarget must be between 0 and 1');
requirePositive(p.aircraft.mass_kg, 'aircraft.mass_kg');
require(all(p.aircraft.inertia_kgm2 > 0), 'aircraft.inertia_kgm2 must be positive');
require(p.aircraft.maxThrustToWeight > 1, 'aircraft.maxThrustToWeight must be above 1, or the aircraft cannot hover');
require(p.guidance.touchdownSpeed_mps < p.landing.touchdownSinkRateLimit_mps, 'guidance.touchdownSpeed_mps must be below landing.touchdownSinkRateLimit_mps');
require(p.guidance.commitHeight_m < p.guidance.hoverAbove_m, 'guidance.commitHeight_m must be below guidance.hoverAbove_m');
require(p.control.step_s < p.aircraft.rotorLag_s / 2, 'control.step_s must be under half of aircraft.rotorLag_s');
require(p.landingStudy.firstStart_s >= p.prediction.window_s + p.guidance.decisionDelay_s, 'landingStudy.firstStart_s must leave a full prediction window');
require(p.landingStudy.startSpacing_s > p.guidance.timeLimit_s, 'landingStudy.startSpacing_s must be longer than guidance.timeLimit_s');

requirePositive(p.prediction.sampleRate_Hz, 'prediction.sampleRate_Hz');
require(isWholeNumber(p.prediction.order) && p.prediction.order >= 1, 'prediction.order must be a whole number of at least 1');
require(p.prediction.window_s * p.prediction.sampleRate_Hz >= 2 * p.prediction.order, ...
    'prediction.window_s must hold at least twice prediction.order samples, or the fit is underdetermined');
require(p.prediction.horizon_s >= p.landing.descentDuration_s, 'prediction.horizon_s must reach at least landing.descentDuration_s');
require(isWholeNumber(p.prediction.decisionSpacing_s * p.prediction.sampleRate_Hz) && isWholeNumber(p.landing.descentDuration_s * p.prediction.sampleRate_Hz), ...
    'prediction.decisionSpacing_s and landing.descentDuration_s must be whole numbers of prediction samples');
require(p.prediction.heightNoise_m >= 0 && p.prediction.speedNoise_mps >= 0 && p.prediction.attitudeNoise_rad >= 0, 'prediction noise levels must not be negative');
require(isWholeNumber(p.prediction.seedCount) && p.prediction.seedCount >= 1, 'prediction.seedCount must be a whole number of at least 1');
require(p.prediction.offlineTraining_s >= p.prediction.window_s, 'prediction.offlineTraining_s must be at least prediction.window_s');
require(isWholeNumber(p.prediction.offlineSeedOffset) && p.prediction.offlineSeedOffset >= p.prediction.seedCount, ...
    'prediction.offlineSeedOffset must be a whole number no smaller than prediction.seedCount, so training seas differ from test seas');
require(p.prediction.demoDuration_s > 0 && p.prediction.demoDuration_s + p.prediction.window_s + p.prediction.horizon_s <= p.study.recordDuration_s, ...
    'prediction.demoDuration_s plus the window and horizon must fit in study.recordDuration_s');

nav = p.navigation;
requirePositive(nav.packetRate_Hz, 'navigation.packetRate_Hz');
require(isWholeNumber(nav.processingRate_Hz / nav.packetRate_Hz), 'navigation.processingRate_Hz must be a whole multiple of navigation.packetRate_Hz');
require(nav.latencyBase_s >= 0 && nav.latencyJitterMean_s >= 0, 'navigation latency terms must not be negative');
require(nav.lossProbability >= 0 && nav.lossProbability < 1, 'navigation.lossProbability must be between 0 and 1');
require(nav.outageRate_perMinute >= 0 && nav.outageMeanDuration_s > 0, 'navigation.outageRate_perMinute must not be negative and navigation.outageMeanDuration_s must be positive');
require(nav.lateralNoise_m >= 0 && nav.lateralSpeedNoise_mps >= 0, 'navigation lateral noise levels must not be negative');
require(nav.bufferDuration_s > 0, 'navigation.bufferDuration_s must be positive');
require(isWholeNumber(nav.modeCount) && nav.modeCount >= 2, 'navigation.modeCount must be a whole number of at least 2');
require(nav.modelBandFloor > 0 && nav.modelBandFloor < 1, 'navigation.modelBandFloor must be between 0 and 1');
requirePositive(nav.spectrumBin_radps, 'navigation.spectrumBin_radps');
require(isWholeNumber(nav.seedCount) && nav.seedCount >= 1, 'navigation.seedCount must be a whole number of at least 1');
require(nav.recordDuration_s > nav.warmUp_s && nav.warmUp_s >= 0, 'navigation.recordDuration_s must be longer than navigation.warmUp_s');
require(all(nav.latencySweep_s >= 0) && all(nav.lossSweep >= 0 & nav.lossSweep < 1), 'navigation sweeps must hold non-negative latencies and loss probabilities below 1');
require(all(nav.noiseScaleSweep > 0) && any(nav.noiseScaleSweep == 1), 'navigation.noiseScaleSweep must hold positive scales including 1');
require(nav.ageBin_s > 0 && nav.maxAge_s > nav.ageBin_s, 'navigation.ageBin_s must be positive and below navigation.maxAge_s');

requirePositive(p.demo.sampleRate_Hz, 'demo.sampleRate_Hz');
requirePositive(p.demo.hoverAbove_m, 'demo.hoverAbove_m');
require(isWholeNumber(p.demo.drawnWaveCount) && p.demo.drawnWaveCount >= 10, 'demo.drawnWaveCount must be a whole number of at least 10');
require(p.demo.slowLinkLatency_s > 0, 'demo.slowLinkLatency_s must be positive');

requirePositive(p.study.recordDuration_s, 'study.recordDuration_s');
requirePositive(p.study.sampleRate_Hz, 'study.sampleRate_Hz');
require(isWholeNumber(p.study.seedCount) && p.study.seedCount >= 1, 'study.seedCount must be a whole number of at least 1');
require(all(p.study.sliceCounts >= 10 & p.study.sliceCounts == round(p.study.sliceCounts)), ...
    'study.sliceCounts must be whole numbers of at least 10');
require(all(p.study.directionCounts >= 1 & p.study.directionCounts == round(p.study.directionCounts)), ...
    'study.directionCounts must be whole numbers of at least 1');
require(isWholeNumber(p.study.directionSeedCount) && p.study.directionSeedCount >= 2, 'study.directionSeedCount must be a whole number of at least 2');
require(p.study.spectrumSegment_s > 0 && p.study.spectrumSegment_s <= p.study.recordDuration_s / 2, ...
    'study.spectrumSegment_s must be positive and at most half the record, so the spectrum averages several segments');
require(p.study.spectrumComparisonFloor > 0 && p.study.spectrumComparisonFloor < 1, 'study.spectrumComparisonFloor must be between 0 and 1');
require(p.study.excerptDuration_s > 0 && p.study.excerptDuration_s <= p.study.recordDuration_s, ...
    'study.excerptDuration_s must be positive and no longer than the record');
end

function requirePositive(value, name)
require(isscalar(value) && isfinite(value) && value > 0, [name ' must be a positive number']);
end

function require(condition, message)
if ~condition
    error('shipland:badParameter', '%s', message);
end
end

function result = isWholeNumber(value)
result = isscalar(value) && isfinite(value) && value == round(value);
end
