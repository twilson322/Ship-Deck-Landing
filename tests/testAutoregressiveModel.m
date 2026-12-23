function testAutoregressiveModel()
%The least-squares fit recovers the coefficients of a known autoregressive process, and a model of
%order 2n forecasts a noise-free sum of n sinusoids exactly, which is the property deck prediction
%relies on for a narrow-band sea.
state = shipland.random.seedStream(3, 2);
[noise, ~] = shipland.random.normal(state, 20000);
values = zeros(20000, 1);
for k = 3:20000
    values(k) = 1.6 * values(k - 1) - 0.8 * values(k - 2) + noise(k);
end
model = shipland.predict.fitAutoregressive(values, 2);
assert(max(abs(model.coefficients - [1.6;
    -0.8])) < 0.02, 'fitted coefficients [%g %g] differ from [1.6 -0.8]', model.coefficients);

k = (1:400)';
signal = @(k) cos(0.3 * k) + 0.5 * cos(0.7 * k + 1) + 0.2 * cos(1.9 * k - 0.4);
history = signal(k);
model = shipland.predict.fitAutoregressive(history, 6);
forecast = shipland.predict.forecastAutoregressive(model, history, 40);
assert(max(abs(forecast - signal(401:440)')) < 1e-6, 'forecast of three sinusoids is not exact');
end
