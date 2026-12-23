function values = sumOfSinusoids(amplitudes, frequency, time)
%SUMOFSINUSOIDS sum_k amplitudes(k, :) * exp(1i * frequency(k) * t) for every column of amplitudes.
%   The real part is the signal. The magnitude is its envelope, which is how wave groups are
%   compared. Returns one row per column of amplitudes and one column per time, working through the
%   times in blocks so the matrix of exponentials stays small for long records.
time = time(:)';
frequency = frequency(:);
values = complex(zeros(size(amplitudes, 2), numel(time)));
blockSize = 1024;
step = diff(time);
evenlySpaced = numel(time) > blockSize && max(abs(step - step(1))) <= 1e-9 * max(1, abs(time(end)));
if evenlySpaced
    % On an even time grid every block is the first one shifted in time, so the exponentials are
    % computed once and each block only rotates them by its start time.
    blockShape = exp(1i * frequency * (time(1:blockSize) - time(1)));
end
for first = 1:blockSize:numel(time)
    block = first:min(first + blockSize - 1, numel(time));
    if evenlySpaced
        rotated = amplitudes .* exp(1i * frequency * time(first));
        values(:, block) = rotated.' * blockShape(:, 1:numel(block));
    else
        values(:, block) = amplitudes.' * exp(1i * frequency * time(block));
    end
end
end
