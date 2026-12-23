function density = directionalSpreading(angle, p)
%DIRECTIONALSPREADING Share of wave energy per radian at each angle (rad) from the mean wave direction.
%   cos^n spreading over +-90 degrees, normalized to unit area. n = 2, the cosine-squared model, is a
%   standard choice for wind-driven seas; larger n narrows the spread, and n = Inf sends every wave
%   in the mean direction (a long-crested sea).
n = p.sea.spreadingExponent;
inside = abs(angle) <= pi / 2;
density = zeros(size(angle));
density(inside) = cos(angle(inside)).^n * gamma(n / 2 + 1) / (sqrt(pi) * gamma(n / 2 + 0.5));
end
