function testAircraftDynamics()
%TESTAIRCRAFTDYNAMICS With no thrust and no air the aircraft falls at g and keeps its rotational
%   energy and angular momentum. At a hover the four rotors carry its weight and nothing moves.
parameters = shipland.defaultParameters();
parameters.wind.airDensity_kgpm3 = 0;
parameters.aircraft.rotorLag_s = 0.05;
state = zeros(17, 1);
state(7) = 1;
state(11:13) = [1.0; -2.0; 0.7];
inertia = parameters.aircraft.inertia_kgm2;
energy = @(motion) 0.5 * sum(inertia .* motion(11:13).^2);
momentum = @(motion) norm(inertia .* motion(11:13));
before = [energy(state), momentum(state)];
step = 1e-3;
derivative = @(motion) shipland.aircraft.derivative(motion, zeros(4, 1), [0;
    0;
    0], 100, parameters);
for k = 1:1000
    k1 = derivative(state);
    k2 = derivative(state + step / 2 * k1);
    k3 = derivative(state + step / 2 * k2);
    k4 = derivative(state + step * k3);
    state = state + step / 6 * (k1 + 2 * k2 + 2 * k3 + k4);
end
assert(abs(state(6) - parameters.environment.gravity_mps2) < 1e-9, ...
    'free fall gained %g m/s in 1 s', state(6));
assert(max(abs([energy(state), momentum(state)] ./ before - 1)) < 1e-9, ...
    'spin energy or momentum drifted');

hover = zeros(17, 1);
hover(7) = 1;
weight = parameters.aircraft.mass_kg * parameters.environment.gravity_mps2;
hover(14:17) = weight / 4;
rate = shipland.aircraft.derivative(hover, hover(14:17), [0; 0; 0], 1e6, parameters);
assert(max(abs(rate)) < 1e-9, 'the hover is not an equilibrium');
end
