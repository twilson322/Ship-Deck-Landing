function age = newestPacketAge(packets, queryTick)
%NEWESTPACKETAGE Ticks between each query tick and the measurement time of the newest packet that had
%   arrived by then, or Inf before the first packet arrives.
received = find(isfinite(packets.arrivalTick));
[arrivals, order] = sort(packets.arrivalTick(received));
newestSend = cummax(packets.sendTick(received(order)));
age = inf(size(queryTick));
count = 0;
for q = 1:numel(queryTick)
    while count < numel(arrivals) && arrivals(count + 1) <= queryTick(q)
        count = count + 1;
    end
    if count > 0
        age(q) = queryTick(q) - newestSend(count);
    end
end
end
