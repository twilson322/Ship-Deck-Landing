function forecast = forecastAutoregressive(model, history, steps)
%FORECASTAUTOREGRESSIVE The next steps samples of a signal, running its autoregressive model forward
%   from the end of history with each predicted sample fed back in as if measured.
order = numel(model.coefficients);
recent = history(end:-1:end - order + 1);
recent = recent(:);
forecast = zeros(steps, 1);
for k = 1:steps
    forecast(k) = model.offset + model.coefficients' * recent;
    recent = [forecast(k); recent(1:end - 1)];
end
end
