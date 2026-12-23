function [arrival, outages] = linkArrivals(sendTime, parameters, seed)
%LINKARRIVALS When each ship data packet sent at sendTime (s) reaches the aircraft, or Inf if it is
%   lost. Latency is parameters.navigation.latencyBase_s plus an exponentially distributed delay
%   with mean parameters.navigation.latencyJitterMean_s, so a slow packet can arrive after the one
%   sent after it. Each packet is also lost with probability parameters.navigation.lossProbability,
%   and every packet sent during an outage is lost. Outages start at random at
%   parameters.navigation.outageRate_perMinute and last an exponentially distributed time with mean
%   parameters.navigation.outageMeanDuration_s. outages holds the start and end time of each outage,
%   one row each.
nav = parameters.navigation;
linkStream = 2;
state = shipland.random.seedStream(seed, linkStream);
count = numel(sendTime);
[lossDraws, state] = shipland.random.uniform(state, count);
[delayDraws, state] = shipland.random.uniform(state, count);
arrival = sendTime(:) + nav.latencyBase_s - nav.latencyJitterMean_s * log(delayDraws);
arrival(lossDraws < nav.lossProbability) = inf;

outages = zeros(0, 2);
if nav.outageRate_perMinute > 0
    rate = nav.outageRate_perMinute / 60;
    expected = ceil(2 * rate * (sendTime(end) - sendTime(1)) + 10);
    draws = shipland.random.uniform(state, 2 * expected);
    starts = sendTime(1) + cumsum(-log(draws(1:expected)) / rate);
    durations = -nav.outageMeanDuration_s * log(draws(expected + 1:end));
    inside = find(starts <= sendTime(end));
    outages = [starts(inside), starts(inside) + durations(inside)];
    for outageIndex = 1:size(outages, 1)
        arrival(sendTime >= outages(outageIndex, 1) & sendTime < outages(outageIndex, 2)) = inf;
    end
end
end
