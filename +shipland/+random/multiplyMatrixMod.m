function C = multiplyMatrixMod(A, B, modulus)
%MULTIPLYMATRIXMOD (A * B) mod modulus, exact for whole-number matrices with entries below modulus <
%2^32.
C = zeros(size(A, 1), size(B, 2));
for row = 1:size(A, 1)
    for column = 1:size(B, 2)
        C(row, column) = ...
            mod(sum(shipland.random.multiplyMod(A(row, :).', B(:, column), modulus)), modulus);
    end
end
end
