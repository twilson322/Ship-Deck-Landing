function testResponseMatchesTimeIntegration()
%The closed-form ship motion equals a numerical integration of each axis's second-order equation,
%x'' + 2 zeta wn x' + wn^2 x = wn^2 f(t), driven by the water's forcing as the moving ship meets it.
%The ship sails in following quartering seas, so some waves are overtaken and arrive at negative
%encounter frequency, and every wave comes from its own direction.
parameters = shipland.defaultParameters();
parameters.sea.frequencySlices = 75;
parameters.sea.directionsPerSlice = 2;
parameters.ship.waveHeading_rad = deg2rad(30);
sea = shipland.sea.synthesizeSea(parameters);
rao = shipland.ship.responseOperators(sea.frequency_radps, parameters, ...
    parameters.ship.waveHeading_rad + sea.directionOffset_rad);
assert(any(rao.encounter_radps < 0), 'test needs overtaken waves');
motion = shipland.ship.shipMotion(sea, parameters);
wave = motion.wave_m;
omega = rao.encounter_radps;

axes = {'heave', 'roll', 'pitch'};
names = {'heave_m', 'roll_rad', 'pitch_rad'};
step = 0.01;
duration = 300;
for axisIndex = 1:numel(axes)
    naturalFrequency = parameters.ship.([axes{axisIndex} 'NaturalFrequency_radps']);
    damping = parameters.ship.([axes{axisIndex} 'DampingRatio']);
    forcing = rao.([axes{axisIndex} 'Forcing']) .* wave;
    closedForm = @(time) real(shipland.sea.sumOfSinusoids([motion.(names{axisIndex}), ...
        1i * omega .* motion.(names{axisIndex})], omega, time));
    derivative = @(time, state) [state(2);
        naturalFrequency^2 * (real(sum(forcing .* exp(1i * omega * time))) - state(1)) - ...
            2 * damping * naturalFrequency * state(2)];

    state = closedForm(0);
    largestError = 0;
    for time = 0:step:duration - step
        k1 = derivative(time, state);
        k2 = derivative(time + step / 2, state + step / 2 * k1);
        k3 = derivative(time + step / 2, state + step / 2 * k2);
        k4 = derivative(time + step, state + step * k3);
        state = state + step / 6 * (k1 + 2 * k2 + 2 * k3 + k4);
        if mod(round((time + step) / step), 100) == 0
            exact = closedForm(time + step);
            largestError = max(largestError, abs(state(1) - exact(1)));
        end
    end
    scale = sqrt(sum(abs(motion.(names{axisIndex})).^2) / 2);
    assert(largestError < 1e-4 * scale, ...
        '%s from integration differs from the closed form by %.2g of its RMS', axes{axisIndex}, ...
        largestError / scale);
end
end
