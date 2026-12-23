function estimate = estimateDeck(method, packets, queryTick, tables, model, noiseSd, bufferTicks)
%ESTIMATEDECK Estimates of one deck coordinate and its rate at each query tick, from the ship
%   packets that have arrived by then. Times are whole ticks of tables.step seconds.
%
%   packets.sendTick, packets.arrivalTick (Inf if lost), packets.position and packets.velocity hold
%   one row per packet. method is one of:
%     'hold' the newest packet's values, as if they were current 'extrapolate' the newest packet's
%     position moved forward by its velocity times its age 'filterOnArrival' a Kalman filter that
%     applies each packet when it arrives, ignoring its delay 'filterAtTimestamp' a Kalman filter
%     that applies each packet at the time it was measured. A packet
%                          that arrives after a newer one is inserted in time order and every later
%                          packet is applied again, so the result equals processing all packets in
%                          time order. Packets older than bufferTicks behind the newest are dropped.
%   The filter estimates are predicted forward from the newest packet to the query time with the
%   deck model, and estimate.variance is the filter's variance of the position estimate.
received = find(isfinite(packets.arrivalTick));
[~, order] = sortrows([packets.arrivalTick(received), packets.sendTick(received)]);
received = received(order);
queryCount = numel(queryTick);
estimate.position = zeros(queryCount, 1);
estimate.velocity = zeros(queryCount, 1);
estimate.variance = nan(queryCount, 1);
estimate.droppedAsTooOld = 0;

if any(strcmp(method, {'hold', 'extrapolate'}))
    newest = 0;
    next = 1;
    for queryIndex = 1:queryCount
        while next <= numel(received) && ...
            packets.arrivalTick(received(next)) <= queryTick(queryIndex)
            candidate = received(next);
            if newest == 0 || packets.sendTick(candidate) > packets.sendTick(newest)
                newest = candidate;
            end
            next = next + 1;
        end
        if newest > 0
            estimate.velocity(queryIndex) = packets.velocity(newest);
            estimate.position(queryIndex) = packets.position(newest);
            if strcmp(method, 'extrapolate')
                age = (queryTick(queryIndex) - packets.sendTick(newest)) * tables.step;
                estimate.position(queryIndex) = estimate.position(queryIndex) + ...
                    packets.velocity(newest) * age;
            end
        end
    end
    return
end

atTimestamp = strcmp(method, 'filterAtTimestamp');
if ~atTimestamp && ~strcmp(method, 'filterOnArrival')
    error('shipland:badArgument', 'Unknown method ''%s''', method);
end
n = size(model.A, 1);
measurementRows = [model.positionRow; model.velocityRow];
measurementNoise = diag(noiseSd(:).^2);
maxSteps = size(tables.transition, 3) - 1;
positionRows = zeros(maxSteps + 1, n);
velocityRows = zeros(maxSteps + 1, n);
positionNoise = zeros(maxSteps + 1, 1);
for k = 0:maxSteps
    positionRows(k + 1, :) = model.positionRow * tables.transition(:, :, k + 1);
    velocityRows(k + 1, :) = model.velocityRow * tables.transition(:, :, k + 1);
    positionNoise(k + 1) = model.positionRow * tables.noise(:, :, k + 1) * model.positionRow';
end

capacity = numel(received);
tick = zeros(capacity, 1);
measured = zeros(2, capacity);
posteriorState = zeros(n, capacity);
posteriorCovariance = zeros(n, n, capacity);
used = 0;
next = 1;
for queryIndex = 1:queryCount
    while next <= numel(received) && packets.arrivalTick(received(next)) <= queryTick(queryIndex)
        packet = received(next);
        next = next + 1;
        if atTimestamp
            packetTick = packets.sendTick(packet);
        else
            packetTick = packets.arrivalTick(packet);
        end
        if used > 0 && packetTick < tick(used) - bufferTicks
            estimate.droppedAsTooOld = estimate.droppedAsTooOld + 1;
            continue
        end
        slot = used + 1;
        while slot > 1 && tick(slot - 1) > packetTick
            slot = slot - 1;
        end
        tick(slot + 1:used + 1) = tick(slot:used);
        measured(:, slot + 1:used + 1) = measured(:, slot:used);
        tick(slot) = packetTick;
        measured(:, slot) = [packets.position(packet); packets.velocity(packet)];
        used = used + 1;
        for arrival = slot:used
            if arrival == 1
                state = zeros(n, 1);
                covariance = model.stationaryCovariance;
            else
                [state, covariance] = predict(posteriorState(:, arrival - 1), ...
                    posteriorCovariance(:, :, arrival - 1), tick(arrival) - tick(arrival - 1), ...
                    tables);
            end
            gain = covariance * measurementRows' / ...
                (measurementRows * covariance * measurementRows' + measurementNoise);
            posteriorState(:, arrival) = state + ...
                gain * (measured(:, arrival) - measurementRows * state);
            covariance = (eye(n) - gain * measurementRows) * covariance;
            posteriorCovariance(:, :, arrival) = (covariance + covariance') / 2;
        end
    end
    if used == 0
        estimate.variance(queryIndex) = model.positionRow * model.stationaryCovariance * ...
            model.positionRow';
        continue
    end
    age = queryTick(queryIndex) - tick(used);
    state = posteriorState(:, used);
    covariance = posteriorCovariance(:, :, used);
    if age > maxSteps
        [state, covariance] = predict(state, covariance, age - maxSteps, tables);
        age = maxSteps;
    end
    estimate.position(queryIndex) = positionRows(age + 1, :) * state;
    estimate.velocity(queryIndex) = velocityRows(age + 1, :) * state;
    estimate.variance(queryIndex) = positionRows(age + 1, :) * covariance * ...
        positionRows(age + 1, :)' + positionNoise(age + 1);
end
end

function [state, covariance] = predict(state, covariance, steps, tables)
maxSteps = size(tables.transition, 3) - 1;
while steps > 0
    k = min(steps, maxSteps);
    transition = tables.transition(:, :, k + 1);
    state = transition * state;
    covariance = transition * covariance * transition' + tables.noise(:, :, k + 1);
    steps = steps - k;
end
end
