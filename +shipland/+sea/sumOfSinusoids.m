function values = sumOfSinusoids(amplitudes, frequency, t)
%SUMOFSINUSOIDS sum_k amplitudes(k, :) * exp(1i * frequency(k) * t) for every column of amplitudes.
%   The real part is the signal. The magnitude is its envelope, which is how wave groups are compared.
%   Returns one row per column of amplitudes and one column per time, working through the times in
%   blocks so the matrix of exponentials stays small for long records.
t = t(:)';
frequency = frequency(:);
values = complex(zeros(size(amplitudes, 2), numel(t)));
blockSize = 1024;
step = diff(t);
evenlySpaced = numel(t) > blockSize && max(abs(step - step(1))) <= 1e-9 * max(1, abs(t(end)));
if evenlySpaced
    % On an even time grid every block is the first one shifted in time, so the exponentials are
    % computed once and each block only rotates them by its start time.
    blockShape = exp(1i * frequency * (t(1:blockSize) - t(1)));
end
for first = 1:blockSize:numel(t)
    block = first:min(first + blockSize - 1, numel(t));
    if evenlySpaced
        rotated = amplitudes .* exp(1i * frequency * t(first));
        values(:, block) = rotated.' * blockShape(:, 1:numel(block));
    else
        values(:, block) = amplitudes.' * exp(1i * frequency * t(block));
    end
end
end
