function testLinkModelStatistics()
%The data link loses the requested share of packets, delays them by the requested mean latency, lets
%some arrive after newer ones, and with outages loses the extra share an outage process predicts.
parameters = shipland.defaultParameters();
sendTime = (0:0.1:5000)';
parameters.navigation.outageRate_perMinute = 0;
arrival = shipland.nav.linkArrivals(sendTime, parameters, 1);
lost = mean(isinf(arrival));
tolerance = 4 * sqrt(parameters.navigation.lossProbability * ...
    (1 - parameters.navigation.lossProbability) / numel(sendTime));
assert(abs(lost - parameters.navigation.lossProbability) < tolerance, ...
    'lost %.4f of packets, expected %.4f', lost, parameters.navigation.lossProbability);
received = isfinite(arrival);
latency = mean(arrival(received) - sendTime(received));
assert(abs(latency - ...
    (parameters.navigation.latencyBase_s + parameters.navigation.latencyJitterMean_s)) < 0.002, ...
    'mean latency %.4f s is wrong', latency);
arrived = arrival(received);
assert(any(arrived(1:end - 1) > arrived(2:end)), 'no packet arrived after a newer one');

parameters = shipland.defaultParameters();
arrival = shipland.nav.linkArrivals(sendTime, parameters, 2);
outageShare = parameters.navigation.outageRate_perMinute / 60 * ...
    parameters.navigation.outageMeanDuration_s;
expected = 1 - (1 - parameters.navigation.lossProbability) * (1 - outageShare);
assert(abs(mean(isinf(arrival)) - expected) < 0.006, ...
    'with outages, lost %.4f of packets, expected about %.4f', mean(isinf(arrival)), expected);
end
