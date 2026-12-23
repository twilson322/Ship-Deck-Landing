function tables = transitionTables(model, step, maxSteps)
%TRANSITIONTABLES The model's exact discrete transition matrix and process noise covariance over
%   k * step seconds for k = 0..maxSteps, from Van Loan's method for one step and repeated
%   composition after that.
n = size(model.A, 1);
blocks = expm([-model.A, model.Q; zeros(n), model.A'] * step);
transition = blocks(n + 1:end, n + 1:end)';
noise = transition * blocks(1:n, n + 1:end);
noise = (noise + noise') / 2;
tables.step = step;
tables.transition = zeros(n, n, maxSteps + 1);
tables.noise = zeros(n, n, maxSteps + 1);
tables.transition(:, :, 1) = eye(n);
for k = 1:maxSteps
    tables.transition(:, :, k + 1) = transition * tables.transition(:, :, k);
    tables.noise(:, :, k + 1) = transition * tables.noise(:, :, k) * transition' + noise;
end
end
