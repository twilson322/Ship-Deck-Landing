function p = defaultParameters()
%DEFAULTPARAMETERS Every tunable value of the ship-landing simulation, in SI units.
%   Field names carry their unit as a suffix. Nothing numeric is fixed elsewhere.
%   Axes: ship x forward, y starboard, z down. Roll is positive starboard down, pitch positive bow up.

p.environment.gravity_mps2 = 9.81;

% Sea state 5 covers significant wave heights from 2.5 to 4 m.
p.sea.significantWaveHeight_m = 3.25;
p.sea.peakPeriod_s = 9.7;
p.sea.peakEnhancement = 3.3;
p.sea.spectralWidthBelowPeak = 0.07;
p.sea.spectralWidthAbovePeak = 0.09;
% Spread of wave directions around the mean, cos^n. 2 (cosine-squared) suits a wind-driven sea;
% Inf makes every wave travel in the mean direction.
p.sea.spreadingExponent = 2;
% 1000 slices are about as narrow as a 30-minute record can resolve. 24 directions per slice give the
% roll resonance, which only waves from some directions excite, enough components
% (results/study_directions.mat).
p.sea.frequencySlices = 1000;
p.sea.directionsPerSlice = 24;
p.sea.seed = 1;
% Wave energy left outside the synthesized frequency band, split evenly between the two tails.
p.sea.omittedEnergyFraction = 0.001;

p.ship.speed_mps = 10 * 1852 / 3600;
% Angle from the ship's heading to the mean direction the waves travel. 180 deg is head seas, 0 deg
% following seas.
p.ship.waveHeading_rad = deg2rad(150);
p.ship.length_m = 130;
p.ship.beam_m = 15;
p.ship.heaveNaturalFrequency_radps = 1.0;
p.ship.heaveDampingRatio = 0.3;
p.ship.rollNaturalFrequency_radps = 0.63;
p.ship.rollDampingRatio = 0.05;
p.ship.pitchNaturalFrequency_radps = 1.0;
p.ship.pitchDampingRatio = 0.3;
% Landing spot relative to the ship's center of gravity: 50 m aft and 8 m above it.
p.ship.landingSpotOffset_m = [-50; 0; -8];

% Fastest closing speed between the aircraft and the deck allowed at touchdown.
p.landing.touchdownSinkRateLimit_mps = 1.5;
% Largest deck tilt (combined roll and pitch) allowed at touchdown, with the aircraft level.
p.landing.deckTiltLimit_rad = deg2rad(10);
% Until the landing controller exists, the aircraft commits, descends for descentDuration_s and meets
% the deck at its own descentSpeed_mps. A landing is allowed only if the predicted deck rise speed at
% touchdown leaves riseSpeedMargin_mps below the limit, and the predicted tilt leaves tiltMargin_rad.
% 0.5 m/s is the smallest margin in marginSweep_mps that keeps 99.5% of allowed landings inside the
% limits (results/study_prediction.mat).
p.landing.descentSpeed_mps = 0.5;
p.landing.descentDuration_s = 4;
p.landing.riseSpeedMargin_mps = 0.5;
p.landing.tiltMargin_rad = deg2rad(2);
p.landing.marginSweep_mps = 0:0.1:0.8;
% Share of allowed landings that must stay inside the limits; riseSpeedMargin_mps is chosen to meet it.
p.landing.allowedSuccessTarget = 0.995;

% Largest distance from the spot's center and largest sliding speed over the deck allowed at touchdown.
p.landing.positionLimit_m = 1.0;
p.landing.slidingSpeedLimit_mps = 0.75;

p.aircraft.mass_kg = 40;
p.aircraft.inertia_kgm2 = [3.2; 3.2; 5.8];
% Four rotors in an X, each armOffset_m forward or back and left or right of the center of mass.
p.aircraft.armOffset_m = 0.65;
p.aircraft.rotorRadius_m = 0.38;
p.aircraft.rotorLag_s = 0.05;
% Yaw torque per newton of rotor thrust.
p.aircraft.yawTorquePerThrust_m = 0.02;
p.aircraft.maxThrustToWeight = 1.8;
p.aircraft.dragArea_m2 = 0.25;
p.aircraft.skidHeight_m = 0.45;

p.wind.airDensity_kgpm3 = 1.225;
% Mean wind over the water, blowing the way the waves travel. 10 m/s is typical of sea state 5.
p.wind.meanSpeed_mps = 10;
% Turbulence follows the Dryden form at low altitude, stronger in the ship's wake close to the deck.
p.wind.turbulenceIntensity = 0.15;
p.wind.lengthHorizontal_m = 60;
p.wind.lengthVertical_m = 15;
p.wind.wakeFactor = 2;
p.wind.wakeHeight_m = 8;

p.guidance.hoverAbove_m = 6;
% Closing speed is descentSpeed_mps from the hover down to flareHeight_m and then slows in proportion
% to height, to touchdownSpeed_mps.
p.guidance.descentSpeed_mps = 1.5;
p.guidance.flareHeight_m = 2;
p.guidance.touchdownSpeed_mps = 0.5;
% Below commitHeight_m the aircraft always finishes the landing.
p.guidance.commitHeight_m = 1.0;
p.guidance.abortPacketAge_s = 1.0;
p.guidance.abortPositionError_m = 1.0;
p.guidance.timeLimit_s = 60;
% A landing decision made now uses ship samples this old, to allow for the link's delay.
p.guidance.decisionDelay_s = 0.5;
% Below levelHeight_m the aircraft stops leaning into the wind and lets it push for the last moment.
% Lower leaves more tilt at touchdown and higher more sliding (results/study_landing.mat).
p.guidance.levelHeight_m = 0.15;

p.control.positionGain_radps = 1.0;
p.control.velocityGain_radps = 2.5;
p.control.integralGain_radps2 = 0.6;
p.control.heightGain_radps = 1.5;
p.control.verticalSpeedGain_radps = 4.0;
p.control.integralLimit_mps2 = 3;
p.control.attitudeGain_radps = 6;
p.control.rateGain_radps = 18;
p.control.maxTilt_rad = deg2rad(20);
p.control.maxVerticalAcceleration_mps2 = 4;
p.control.step_s = 0.005;
% The aircraft's own position and velocity relative to the ship's mean track, from satellite and
% inertial navigation. The errors wander with the given correlation time.
p.control.ownPositionError_m = 0.05;
p.control.ownVelocityError_mps = 0.05;
p.control.ownErrorTime_s = 10;

p.landingStudy.seedCount = 20;
p.landingStudy.landingsPerSea = 20;
p.landingStudy.firstStart_s = 130;
p.landingStudy.startSpacing_s = 80;
p.landingStudy.waveHeightSweep_m = [2, 3.25, 4, 5, 6];
p.landingStudy.levelHeightSweep_m = [0, 0.15, 0.25, 0.35, 0.5];
p.landingStudy.sweepSeedCount = 10;

% Deck-motion prediction: an autoregressive model refitted on a sliding window of ship sensor data.
p.prediction.sampleRate_Hz = 2;
p.prediction.order = 30;
p.prediction.window_s = 120;
p.prediction.horizon_s = 8;
p.prediction.decisionSpacing_s = 0.5;
p.prediction.heightNoise_m = 0.02;
p.prediction.speedNoise_mps = 0.02;
p.prediction.attitudeNoise_rad = deg2rad(0.1);
p.prediction.seedCount = 20;
% For comparison, the same model fitted once on an hour of a different sea of the same sea state.
p.prediction.offlineTraining_s = 3600;
p.prediction.offlineSeedOffset = 1000;
p.prediction.demoDuration_s = 600;

% Ship data link: the ship sends its motion data at packetRate_Hz. Each packet takes latencyBase_s plus
% an exponentially distributed delay, is lost with lossProbability, and is lost during outages.
p.navigation.packetRate_Hz = 10;
p.navigation.processingRate_Hz = 50;
p.navigation.latencyBase_s = 0.08;
p.navigation.latencyJitterMean_s = 0.02;
p.navigation.lossProbability = 0.02;
p.navigation.outageRate_perMinute = 1;
p.navigation.outageMeanDuration_s = 1;
p.navigation.lateralNoise_m = 0.02;
p.navigation.lateralSpeedNoise_mps = 0.02;
% Packets measured more than bufferDuration_s before the newest one applied are discarded.
p.navigation.bufferDuration_s = 1;
% Deck model for the filter: modeCount oscillators across the band where the deck spectrum holds at
% least modelBandFloor of its peak.
p.navigation.modeCount = 16;
p.navigation.modelBandFloor = 0.01;
p.navigation.spectrumBin_radps = 0.005;
p.navigation.seedCount = 10;
p.navigation.recordDuration_s = 300;
p.navigation.warmUp_s = 10;
p.navigation.latencySweep_s = [0, 0.05, 0.1, 0.2, 0.3, 0.5];
p.navigation.lossSweep = [0, 0.02, 0.05, 0.1, 0.2];
% The fitted model's spectrum holds more energy above the deck's band than the deck does, so its
% stated variance is too large. These scales of its process noise test whether that costs accuracy.
p.navigation.noiseScaleSweep = [0.1, 0.3, 1];
p.navigation.ageBin_s = 0.1;
p.navigation.maxAge_s = 3;

p.demo.sampleRate_Hz = 10;
p.demo.hoverAbove_m = 6;
p.demo.drawnWaveCount = 64;
% The page also shows what the aircraft knows about the deck over a link with this mean delay.
p.demo.slowLinkLatency_s = 0.5;

p.study.recordDuration_s = 1800;
p.study.sampleRate_Hz = 4;
p.study.seedCount = 100;
p.study.sliceCounts = [200, 500, 1000, 2000, 4000];
p.study.directionCounts = [1, 4, 8, 16, 24];
p.study.directionSeedCount = 50;
p.study.spectrumSegment_s = 512;
% Measured and target spectra are compared only where the target holds at least this share of its peak.
p.study.spectrumComparisonFloor = 0.05;
p.study.excerptDuration_s = 120;
end
