function testSeaMatchesSpectrum()
%Over 20 thirty-minute records, the measured wave variance matches the spectrum within the spread a
%real sea would show, the averaged spectrum peaks within one frequency bin of the target peak and
%follows the target's shape, and the record-to-record spread is close to that of a Gaussian sea.
p = shipland.defaultParameters();
seeds = 1:20;
prediction = shipland.analysis.spectralPrediction(p);
t = 0:1 / p.study.sampleRate_Hz:p.study.recordDuration_s;
ratios = zeros(numel(seeds), 1);
for k = seeds
    p.sea.seed = k;
    elevation = shipland.sea.waveElevation(shipland.sea.synthesizeSea(p), t);
    ratios(k) = var(elevation) / prediction.waveElevation_m^2;
    [frequency, spectrum] = shipland.analysis.powerSpectrum(elevation, p.study.sampleRate_Hz, p.study.spectrumSegment_s);
    if k == 1
        meanSpectrum = zeros(size(spectrum));
    end
    meanSpectrum = meanSpectrum + spectrum / numel(seeds);
end
spread = prediction.recordSpread.waveElevation_m;
assert(abs(mean(ratios) - 1) < 3 * 1.2 * spread / sqrt(numel(seeds)), 'mean wave variance is off by %.1f%%', 100 * (mean(ratios) - 1));
assert(std(ratios) > 0.6 * spread && std(ratios) < 1.6 * spread, 'record spread %.3f is far from the Gaussian %.3f', std(ratios), spread);
binWidth = frequency(2) - frequency(1);
peak = shipland.analysis.spectrumPeak(frequency, meanSpectrum);
% With 120 segments per bin the top of the spectrum is noisy, so the peak is checked to one bin.
assert(abs(peak - 2 * pi / p.sea.peakPeriod_s) < binWidth, 'averaged spectrum peaks at %.4f rad/s, not %.4f', peak, 2 * pi / p.sea.peakPeriod_s);
% Each bin averages 120 segments here, so about 9% scatter per bin is expected.
target = shipland.sea.jonswapSpectrum(frequency, p);
compared = target >= 0.25 * max(target);
assert(max(abs(meanSpectrum(compared) ./ target(compared) - 1)) < 0.3, 'averaged spectrum departs from the target shape');
end
