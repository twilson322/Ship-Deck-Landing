function parameters = defaultParameters()
%DEFAULTPARAMETERS Every tunable value of the ship-landing simulation, in SI units. Field names
%   carry their unit as a suffix. Nothing numeric is fixed elsewhere. Axes: ship x forward, y
%   starboard, z down. Roll is positive starboard down, pitch positive bow up.

parameters.environment.gravity_mps2 = 9.81;

% Sea state 5 covers significant wave heights from 2.5 to 4 m.
parameters.sea.significantWaveHeight_m = 3.25;
parameters.sea.peakPeriod_s = 9.7;
parameters.sea.peakEnhancement = 3.3;
parameters.sea.spectralWidthBelowPeak = 0.07;
parameters.sea.spectralWidthAbovePeak = 0.09;
% Spread of wave directions around the mean, cos^n. 2 (cosine-squared) suits a wind-driven sea;
% Inf makes every wave travel in the mean direction.
parameters.sea.spreadingExponent = 2;
% 1000 slices are about as narrow as a 30-minute record can resolve. 24 directions per slice give
% the roll resonance, which only waves from some directions excite, enough components
% (results/study_directions.mat).
parameters.sea.frequencySlices = 1000;
parameters.sea.directionsPerSlice = 24;
parameters.sea.seed = 1;
% Wave energy left outside the synthesized frequency band, split evenly between the two tails.
parameters.sea.omittedEnergyFraction = 0.001;

parameters.ship.speed_mps = 10 * 1852 / 3600;
% Angle from the ship's heading to the mean direction the waves travel. 180 deg is head seas, 0 deg
% following seas.
parameters.ship.waveHeading_rad = deg2rad(150);
parameters.ship.length_m = 130;
parameters.ship.beam_m = 15;
parameters.ship.heaveNaturalFrequency_radps = 1.0;
parameters.ship.heaveDampingRatio = 0.3;
parameters.ship.rollNaturalFrequency_radps = 0.63;
parameters.ship.rollDampingRatio = 0.05;
parameters.ship.pitchNaturalFrequency_radps = 1.0;
parameters.ship.pitchDampingRatio = 0.3;
% Landing spot relative to the ship's center of gravity: 50 m aft and 8 m above it.
parameters.ship.landingSpotOffset_m = [-50; 0; -8];

% Fastest closing speed between the aircraft and the deck allowed at touchdown.
parameters.landing.touchdownSinkRateLimit_mps = 1.5;
% Largest deck tilt (combined roll and pitch) allowed at touchdown, with the aircraft level.
parameters.landing.deckTiltLimit_rad = deg2rad(10);
% Until the landing controller exists, the aircraft commits, descends for descentDuration_s and
% meets the deck at its own descentSpeed_mps. A landing is allowed only if the predicted deck rise
% speed at touchdown leaves riseSpeedMargin_mps below the limit, and the predicted tilt leaves
% tiltMargin_rad. 0.5 m/s is the smallest margin in marginSweep_mps that keeps 99.5% of allowed
% landings inside the limits (results/study_prediction.mat).
parameters.landing.descentSpeed_mps = 0.5;
parameters.landing.descentDuration_s = 4;
parameters.landing.riseSpeedMargin_mps = 0.5;
parameters.landing.tiltMargin_rad = deg2rad(2);
parameters.landing.marginSweep_mps = 0:0.1:0.8;
% Share of allowed landings that must stay inside the limits; riseSpeedMargin_mps is chosen to meet
% it.
parameters.landing.allowedSuccessTarget = 0.995;

% Largest distance from the spot's center and largest sliding speed over the deck allowed at
% touchdown.
parameters.landing.positionLimit_m = 1.0;
parameters.landing.slidingSpeedLimit_mps = 0.75;

parameters.aircraft.mass_kg = 40;
parameters.aircraft.inertia_kgm2 = [3.2; 3.2; 5.8];
% Four rotors in an X, each armOffset_m forward or back and left or right of the center of mass.
parameters.aircraft.armOffset_m = 0.65;
parameters.aircraft.rotorRadius_m = 0.38;
parameters.aircraft.rotorLag_s = 0.05;
% Yaw torque per newton of rotor thrust.
parameters.aircraft.yawTorquePerThrust_m = 0.02;
parameters.aircraft.maxThrustToWeight = 1.8;
parameters.aircraft.dragArea_m2 = 0.25;
parameters.aircraft.skidHeight_m = 0.45;

parameters.wind.airDensity_kgpm3 = 1.225;
% Mean wind over the water, blowing the way the waves travel. 10 m/s is typical of sea state 5.
parameters.wind.meanSpeed_mps = 10;
% Turbulence follows the Dryden form at low altitude, stronger in the ship's wake close to the deck.
parameters.wind.turbulenceIntensity = 0.15;
parameters.wind.lengthHorizontal_m = 60;
parameters.wind.lengthVertical_m = 15;
parameters.wind.wakeFactor = 2;
parameters.wind.wakeHeight_m = 8;

parameters.guidance.hoverAbove_m = 6;
% Closing speed is descentSpeed_mps from the hover down to flareHeight_m and then slows in
% proportion to height, to touchdownSpeed_mps.
parameters.guidance.descentSpeed_mps = 1.5;
parameters.guidance.flareHeight_m = 2;
parameters.guidance.touchdownSpeed_mps = 0.5;
% Below commitHeight_m the aircraft always finishes the landing.
parameters.guidance.commitHeight_m = 1.0;
parameters.guidance.abortPacketAge_s = 1.0;
parameters.guidance.abortPositionError_m = 1.0;
parameters.guidance.timeLimit_s = 60;
% A landing decision made now uses ship samples this old, to allow for the link's delay.
parameters.guidance.decisionDelay_s = 0.5;
% Below levelHeight_m the aircraft stops leaning into the wind and lets it push for the last moment.
% Lower leaves more tilt at touchdown and higher more sliding (results/study_landing.mat).
parameters.guidance.levelHeight_m = 0.15;

parameters.control.positionGain_radps = 1.0;
parameters.control.velocityGain_radps = 2.5;
parameters.control.integralGain_radps2 = 0.6;
parameters.control.heightGain_radps = 1.5;
parameters.control.verticalSpeedGain_radps = 4.0;
parameters.control.integralLimit_mps2 = 3;
parameters.control.attitudeGain_radps = 6;
parameters.control.rateGain_radps = 18;
parameters.control.maxTilt_rad = deg2rad(20);
parameters.control.maxVerticalAcceleration_mps2 = 4;
parameters.control.step_s = 0.005;
% The aircraft's own position and velocity relative to the ship's mean track, from satellite and
% inertial navigation. The errors wander with the given correlation time.
parameters.control.ownPositionError_m = 0.05;
parameters.control.ownVelocityError_mps = 0.05;
parameters.control.ownErrorTime_s = 10;

parameters.landingStudy.seedCount = 20;
parameters.landingStudy.landingsPerSea = 20;
parameters.landingStudy.firstStart_s = 130;
parameters.landingStudy.startSpacing_s = 80;
parameters.landingStudy.waveHeightSweep_m = [2, 3.25, 4, 5, 6];
parameters.landingStudy.levelHeightSweep_m = [0, 0.15, 0.25, 0.35, 0.5];
parameters.landingStudy.sweepSeedCount = 10;

% Deck-motion prediction: an autoregressive model refitted on a sliding window of ship sensor data.
parameters.prediction.sampleRate_Hz = 2;
parameters.prediction.order = 30;
parameters.prediction.window_s = 120;
parameters.prediction.horizon_s = 8;
parameters.prediction.decisionSpacing_s = 0.5;
parameters.prediction.heightNoise_m = 0.02;
parameters.prediction.speedNoise_mps = 0.02;
parameters.prediction.attitudeNoise_rad = deg2rad(0.1);
parameters.prediction.seedCount = 20;
% For comparison, the same model fitted once on an hour of a different sea of the same sea state.
parameters.prediction.offlineTraining_s = 3600;
parameters.prediction.offlineSeedOffset = 1000;
parameters.prediction.demoDuration_s = 600;

% Ship data link: the ship sends its motion data at packetRate_Hz. Each packet takes latencyBase_s
% plus an exponentially distributed delay, is lost with lossProbability, and is lost during outages.
parameters.navigation.packetRate_Hz = 10;
parameters.navigation.processingRate_Hz = 50;
parameters.navigation.latencyBase_s = 0.08;
parameters.navigation.latencyJitterMean_s = 0.02;
parameters.navigation.lossProbability = 0.02;
parameters.navigation.outageRate_perMinute = 1;
parameters.navigation.outageMeanDuration_s = 1;
parameters.navigation.lateralNoise_m = 0.02;
parameters.navigation.lateralSpeedNoise_mps = 0.02;
% Packets measured more than bufferDuration_s before the newest one applied are discarded.
parameters.navigation.bufferDuration_s = 1;
% Deck model for the filter: modeCount oscillators across the band where the deck spectrum holds at
% least modelBandFloor of its peak.
parameters.navigation.modeCount = 16;
parameters.navigation.modelBandFloor = 0.01;
parameters.navigation.spectrumBin_radps = 0.005;
parameters.navigation.seedCount = 10;
parameters.navigation.recordDuration_s = 300;
parameters.navigation.warmUp_s = 10;
parameters.navigation.latencySweep_s = [0, 0.05, 0.1, 0.2, 0.3, 0.5];
parameters.navigation.lossSweep = [0, 0.02, 0.05, 0.1, 0.2];
% The fitted model's spectrum holds more energy above the deck's band than the deck does, so its
% stated variance is too large. These scales of its process noise test whether that costs accuracy.
parameters.navigation.noiseScaleSweep = [0.1, 0.3, 1];
parameters.navigation.ageBin_s = 0.1;
parameters.navigation.maxAge_s = 3;

parameters.demo.sampleRate_Hz = 10;
parameters.demo.hoverAbove_m = 6;
parameters.demo.drawnWaveCount = 64;
% The page also shows what the aircraft knows about the deck over a link with this mean delay.
parameters.demo.slowLinkLatency_s = 0.5;

parameters.study.recordDuration_s = 1800;
parameters.study.sampleRate_Hz = 4;
parameters.study.seedCount = 100;
parameters.study.sliceCounts = [200, 500, 1000, 2000, 4000];
parameters.study.directionCounts = [1, 4, 8, 16, 24];
parameters.study.directionSeedCount = 50;
parameters.study.spectrumSegment_s = 512;
% Measured and target spectra are compared only where the target holds at least this share of its
% peak.
parameters.study.spectrumComparisonFloor = 0.05;
parameters.study.excerptDuration_s = 120;
end
