function testLinkModelStatistics()
%The data link loses the requested share of packets, delays them by the requested mean latency, lets
%some arrive after newer ones, and with outages loses the extra share an outage process predicts.
p = shipland.defaultParameters();
sendTime = (0:0.1:5000)';
p.navigation.outageRate_perMinute = 0;
arrival = shipland.nav.linkArrivals(sendTime, p, 1);
lost = mean(isinf(arrival));
tolerance = 4 * sqrt(p.navigation.lossProbability * (1 - p.navigation.lossProbability) / numel(sendTime));
assert(abs(lost - p.navigation.lossProbability) < tolerance, 'lost %.4f of packets, expected %.4f', lost, p.navigation.lossProbability);
received = isfinite(arrival);
latency = mean(arrival(received) - sendTime(received));
assert(abs(latency - (p.navigation.latencyBase_s + p.navigation.latencyJitterMean_s)) < 0.002, 'mean latency %.4f s is wrong', latency);
arrived = arrival(received);
assert(any(arrived(1:end - 1) > arrived(2:end)), 'no packet arrived after a newer one');

p = shipland.defaultParameters();
arrival = shipland.nav.linkArrivals(sendTime, p, 2);
outageShare = p.navigation.outageRate_perMinute / 60 * p.navigation.outageMeanDuration_s;
expected = 1 - (1 - p.navigation.lossProbability) * (1 - outageShare);
assert(abs(mean(isinf(arrival)) - expected) < 0.006, 'with outages, lost %.4f of packets, expected about %.4f', mean(isinf(arrival)), expected);
end
