function demo = demoMotion(p)
%DEMOMOTION Motion for the interactive page: the ship's heave, roll and pitch and the landing spot's
%   height and rise speed in seed 1's sea, over the same stretch of time as the predictor's demo
%   decisions plus one descent. Also a 64-wave sea with the same spectrum and spreading, used only to
%   draw the water surface, since drawing all of the simulated sea's waves every frame would be too slow,
%   and what the aircraft knows about the deck's height over two data links (see navigationDemo).
demo.parameters = p;
q = p;
q.sea.seed = 1;
start = p.prediction.window_s;
demo.time_s = (start:1 / p.demo.sampleRate_Hz:start + p.prediction.demoDuration_s + p.landing.descentDuration_s)';
deck = shipland.ship.deckMotion(shipland.ship.shipMotion(shipland.sea.synthesizeSea(q), q), demo.time_s, q);
demo.heave_m = deck.heave_m';
demo.roll_rad = deck.roll_rad';
demo.pitch_rad = deck.pitch_rad';
demo.spotHeight_m = -(deck.spotPosition_m(3, :)' - q.ship.landingSpotOffset_m(3));
demo.riseSpeed_mps = -deck.spotVelocity_mps(3, :)';

drawn = q;
drawn.sea.frequencySlices = p.demo.drawnWaveCount;
drawn.sea.directionsPerSlice = 1;
surface = shipland.sea.synthesizeSea(drawn, 'fixedAmplitudes');
demo.drawnWaves.amplitude_m = surface.amplitude_m;
demo.drawnWaves.wavenumber_radpm = surface.wavenumber_radpm;
demo.drawnWaves.heading_rad = p.ship.waveHeading_rad + surface.directionOffset_rad;
demo.drawnWaves.encounter_radps = shipland.sea.encounterFrequency(surface.frequency_radps, q, demo.drawnWaves.heading_rad);
demo.drawnWaves.phase_rad = surface.phase_rad;
demo.navigation = shipland.analysis.navigationDemo(p, demo.time_s);
end
