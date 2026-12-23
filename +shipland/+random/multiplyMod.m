function product = multiplyMod(first, second, modulus)
%MULTIPLYMOD (a .* b) mod modulus, exact for whole numbers 0 <= a, b < modulus < 2^32. A direct
%   product can reach 2^64, past the 2^53 limit below which doubles hold whole numbers exactly, so a
%   is split at 2^17 and every partial product stays below 2^50.
split = 2^17;
high = floor(first / split);
low = first - high * split;
product = mod(mod(high .* second, modulus) * split + low .* second, modulus);
end
