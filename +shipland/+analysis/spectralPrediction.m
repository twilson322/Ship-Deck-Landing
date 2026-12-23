function predicted = spectralPrediction(parameters)
%SPECTRALPREDICTION Standard deviation of the wave height and of each ship and landing-spot motion,
%   integrated from the continuous directional wave spectrum and the response operators:
%   var = double integral of |H(w, heading)|^2 S(w) D(angle) over frequency and direction.
%   It shares no random numbers or wave components with a synthesized sea, so it is an independent
%   check on the synthesis and on the time-domain motion. Spot motions use small-angle kinematics.
%
%   predicted.recordSpread holds, for each quantity, the relative standard deviation of the variance
%   measured from one record of parameters.study.recordDuration_s seconds of an ideal Gaussian sea:
%   sqrt(2 pi integral(S^2) / T) / integral(S), with S the spectrum the record is sampled in.
%   predicted.onBoardWavePeak_radps is where the wave spectrum seen from the moving ship peaks.
grid = shipland.analysis.responseGrid(parameters);
energy = grid.energy;
rao = grid.rao;
gains = grid.gains;
omega = grid.omega;
angle = grid.angle;

binWidth = 1e-3;
fixedPointFrequency = repmat(omega, numel(angle), 1);
names = fieldnames(gains);
for nameIndex = 1:numel(names)
    response = abs(gains.(names{nameIndex})).^2 .* energy;
    predicted.(names{nameIndex}) = sqrt(sum(response(:)));
    % The wave height is measured at a fixed point; ship motions are recorded on board, where each
    % wave arrives at its encounter frequency.
    if strcmp(names{nameIndex}, 'waveElevation_m')
        seenAt = fixedPointFrequency;
    else
        seenAt = abs(rao.encounter_radps);
    end
    recorded = shipland.analysis.binnedDensity(seenAt(:), response(:), binWidth);
    predicted.recordSpread.(names{nameIndex}) = sqrt(2 * pi * sum(recorded.^2) * binWidth / ...
        parameters.study.recordDuration_s) / sum(response(:));
end

peakBinWidth = 5e-3;
onBoard = shipland.analysis.binnedDensity(abs(rao.encounter_radps(:)), energy(:), peakBinWidth);
predicted.onBoardWavePeak_radps = shipland.analysis.spectrumPeak((0:numel(onBoard) - 1)' * ...
    peakBinWidth, onBoard);
end
