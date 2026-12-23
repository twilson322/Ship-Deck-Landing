function demo = demoMotion(parameters)
%DEMOMOTION Motion for the interactive page: the ship's heave, roll and pitch and the landing spot's
%   height and rise speed in seed 1's sea, over the same stretch of time as the predictor's demo
%   decisions plus one descent. Also a 64-wave sea with the same spectrum and spreading, used only
%   to draw the water surface, since drawing all of the simulated sea's waves every frame would be
%   too slow, and what the aircraft knows about the deck's height over two data links (see
%   navigationDemo).
demo.parameters = parameters;
variant = parameters;
variant.sea.seed = 1;
start = parameters.prediction.window_s;
demo.time_s = (start:1 / parameters.demo.sampleRate_Hz:start + ...
    parameters.prediction.demoDuration_s + parameters.landing.descentDuration_s)';
deck = shipland.ship.deckMotion(shipland.ship.shipMotion(shipland.sea.synthesizeSea(variant), ...
    variant), demo.time_s, variant);
demo.heave_m = deck.heave_m';
demo.roll_rad = deck.roll_rad';
demo.pitch_rad = deck.pitch_rad';
demo.spotHeight_m = -(deck.spotPosition_m(3, :)' - variant.ship.landingSpotOffset_m(3));
demo.riseSpeed_mps = -deck.spotVelocity_mps(3, :)';

drawn = variant;
drawn.sea.frequencySlices = parameters.demo.drawnWaveCount;
drawn.sea.directionsPerSlice = 1;
surface = shipland.sea.synthesizeSea(drawn, 'fixedAmplitudes');
demo.drawnWaves.amplitude_m = surface.amplitude_m;
demo.drawnWaves.wavenumber_radpm = surface.wavenumber_radpm;
demo.drawnWaves.heading_rad = parameters.ship.waveHeading_rad + surface.directionOffset_rad;
demo.drawnWaves.encounter_radps = shipland.sea.encounterFrequency(surface.frequency_radps, ...
    variant, demo.drawnWaves.heading_rad);
demo.drawnWaves.phase_rad = surface.phase_rad;
demo.navigation = shipland.analysis.navigationDemo(parameters, demo.time_s);
end
