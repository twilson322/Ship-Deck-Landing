function model = fitAutoregressive(history, order)
%FITAUTOREGRESSIVE Least-squares autoregressive model with a constant term of a sampled signal: x(k)
%   = offset + sum_j coefficients(j) * x(k - j), fitted on every sample of history that has order
%   samples before it. The constant term lets a signal with a steady offset (a ship listing in a
%   beam wind) be predicted without first subtracting a noisy window mean, which would break the
%   exact recurrence a sum of sinusoids obeys.
history = history(:);
rows = (order + 1:numel(history))';
solution = [ones(numel(rows), 1), history(rows - (1:order))] \ history(rows);
model.offset = solution(1);
model.coefficients = solution(2:end);
end
