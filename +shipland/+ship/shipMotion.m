function motion = shipMotion(sea, parameters)
%SHIPMOTION Complex amplitude of each wave component's contribution to heave, roll and pitch, and
%   the encounter frequency at which the ship feels it. Motion(t) = real(sum(amplitude .* exp(1i w
%   t))).
rao = shipland.ship.responseOperators(sea.frequency_radps, parameters, ...
    parameters.ship.waveHeading_rad + sea.directionOffset_rad);
wave = sea.amplitude_m .* exp(1i * sea.phase_rad);
motion.encounter_radps = rao.encounter_radps;
motion.wave_m = wave;
motion.heave_m = rao.heave .* wave;
motion.roll_rad = rao.roll .* wave;
motion.pitch_rad = rao.pitch .* wave;
end
