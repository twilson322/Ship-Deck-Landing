function testResponseMatchesTimeIntegration()
%The closed-form ship motion equals a numerical integration of each axis's second-order equation,
%x'' + 2 zeta wn x' + wn^2 x = wn^2 f(t), driven by the water's forcing as the moving ship meets it.
%The ship sails in following quartering seas, so some waves are overtaken and arrive at negative
%encounter frequency, and every wave comes from its own direction.
p = shipland.defaultParameters();
p.sea.frequencySlices = 75;
p.sea.directionsPerSlice = 2;
p.ship.waveHeading_rad = deg2rad(30);
sea = shipland.sea.synthesizeSea(p);
rao = shipland.ship.responseOperators(sea.frequency_radps, p, p.ship.waveHeading_rad + sea.directionOffset_rad);
assert(any(rao.encounter_radps < 0), 'test needs overtaken waves');
motion = shipland.ship.shipMotion(sea, p);
wave = motion.wave_m;
w = rao.encounter_radps;

axes = {'heave', 'roll', 'pitch'};
names = {'heave_m', 'roll_rad', 'pitch_rad'};
step = 0.01;
duration = 300;
for k = 1:numel(axes)
    naturalFrequency = p.ship.([axes{k} 'NaturalFrequency_radps']);
    damping = p.ship.([axes{k} 'DampingRatio']);
    forcing = rao.([axes{k} 'Forcing']) .* wave;
    closedForm = @(t) real(shipland.sea.sumOfSinusoids([motion.(names{k}), 1i * w .* motion.(names{k})], w, t));
    derivative = @(t, x) [x(2); naturalFrequency^2 * (real(sum(forcing .* exp(1i * w * t))) - x(1)) - 2 * damping * naturalFrequency * x(2)];

    x = closedForm(0);
    largestError = 0;
    for t = 0:step:duration - step
        k1 = derivative(t, x);
        k2 = derivative(t + step / 2, x + step / 2 * k1);
        k3 = derivative(t + step / 2, x + step / 2 * k2);
        k4 = derivative(t + step, x + step * k3);
        x = x + step / 6 * (k1 + 2 * k2 + 2 * k3 + k4);
        if mod(round((t + step) / step), 100) == 0
            exact = closedForm(t + step);
            largestError = max(largestError, abs(x(1) - exact(1)));
        end
    end
    scale = sqrt(sum(abs(motion.(names{k})).^2) / 2);
    assert(largestError < 1e-4 * scale, '%s from integration differs from the closed form by %.2g of its RMS', axes{k}, largestError / scale);
end
end
