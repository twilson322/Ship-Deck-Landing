function spectra = deckSpectra(parameters)
%DECKSPECTRA One-sided spectra (m^2 s/rad) of the landing spot's height and side-to-side position as
%   the ship's sensors record them, against encounter frequency (rad/s). They come from the
%   directional wave spectrum and the ship's response, with no random numbers.
grid = shipland.analysis.responseGrid(parameters);
binWidth = parameters.navigation.spectrumBin_radps;
seenAt = abs(grid.rao.encounter_radps(:));
height = shipland.analysis.binnedDensity(seenAt, ...
    abs(grid.gains.spotVertical_m(:)).^2 .* grid.energy(:), binWidth);
lateral = shipland.analysis.binnedDensity(seenAt, ...
    abs(grid.gains.spotLateral_m(:)).^2 .* grid.energy(:), binWidth);
count = min(numel(height), numel(lateral));
spectra.frequency_radps = (0:count - 1)' * binWidth;
spectra.height_m2spr = height(1:count);
spectra.lateral_m2spr = lateral(1:count);
end
