"""Fills docs/page.template.json and docs/README.template.md with numbers, charts and the interactive
demo from the saved studies, and writes the project page's data file, its entry in the site registry
and README.md.

Run from the repository root after the studies and tests:
    python3 tools/export_web_data.py <site project folder> <site registry projects.json>
Every number on the page and in the README comes from results/; nothing is typed in by hand.
"""
import json
import math
import re
import sys
from pathlib import Path

import numpy as np
import scipy.io as sio

from landing_results import flight_parameters, landing_numbers, reference_landings

SLUG = "ship-deck-landing"
SITE_URL = f"https://whoistristanwilson.com/{SLUG}/"
KNOT_MPS = 1852 / 3600


def load(name, key="study"):
    return sio.loadmat(Path("results") / name, squeeze_me=True, struct_as_record=False)[key]


def rounded(values, digits):
    return [None if not math.isfinite(v) else round(float(v), digits) for v in np.ravel(values)]


def percent(fraction, digits=1):
    return f"{100 * fraction:.{digits}f}"


def signed_percent(fraction):
    return f"{100 * fraction:+.1f}%".replace("-", "−")


def two_sided_exceedance(tolerance, standard_deviation):
    """Chance that a normally distributed error falls outside +-tolerance."""
    return math.erfc(tolerance / (standard_deviation * math.sqrt(2)))


def sea_numbers(sea, components, directions):
    p = sea.parameters
    prediction = sea.prediction
    quantities = list(sea.quantities)
    variances = sea.variances
    seeds = len(sea.seeds)
    ratio = variances / sea.predictedVariances
    rms_difference = np.sqrt(ratio.mean(axis=0)) - 1
    rms_standard_error = ratio.std(axis=0, ddof=1) / math.sqrt(seeds) / 2
    shown = ["heave_m", "roll_rad", "pitch_rad", "spotVertical_m", "spotVerticalVelocity_mps", "spotLateral_m"]
    labels = {"heave_m": ("Heave", "m", 1), "roll_rad": ("Roll", "°", 180 / math.pi), "pitch_rad": ("Pitch", "°", 180 / math.pi),
              "spotVertical_m": ("Spot height", "m", 1), "spotVerticalVelocity_mps": ("Spot vertical speed", "m/s", 1),
              "spotLateral_m": ("Spot side-to-side", "m", 1)}
    rows = []
    for name in shown:
        k = quantities.index(name)
        label, unit, scale = labels[name]
        rows.append([f"{label}, {unit}", f"{math.sqrt(sea.predictedVariances[k]) * scale:#.3g}", f"{math.sqrt(variances[:, k].mean()) * scale:#.3g}",
                     f"{signed_percent(rms_difference[k])} ± {percent(rms_standard_error[k])}%"])
    index = [quantities.index(name) for name in shown]

    slice_counts = [int(c) for c in np.atleast_1d(components.sliceCounts)]
    default_slices = slice_counts.index(int(p.sea.frequencySlices))
    smallest = slice_counts.index(200)
    spread = np.atleast_2d(components.spreadRatio)
    fixed = np.atleast_2d(components.fixedAmplitudeSpreadRatio)
    slice_widths = np.atleast_1d(components.sliceWidth_radps)
    repetition = sea.repetition
    at_period = int(np.argmin(np.abs(repetition.lag_s - repetition.period_s)))

    direction_counts = [int(c) for c in np.atleast_1d(directions.directionCounts)]
    direction_quantities = list(directions.quantities)
    roll_column = direction_quantities.index("roll_rad")
    scatter = np.atleast_2d(directions.longRunScatter)

    numbers = {
        "waveCount": f"{int(p.sea.frequencySlices * p.sea.directionsPerSlice):,}",
        "frequencySlices": f"{int(p.sea.frequencySlices):,}",
        "directionsPerSlice": f"{int(p.sea.directionsPerSlice)}",
        "seedCount": f"{seeds}",
        "hsTarget": f"{p.sea.significantWaveHeight_m:.2f}",
        "peakPeriod": f"{p.sea.peakPeriod_s:.1f}",
        "peakEnhancement": f"{p.sea.peakEnhancement:.1f}",
        "shipLength": f"{p.ship.length_m:.0f}",
        "shipBeam": f"{p.ship.beam_m:.0f}",
        "shipSpeedKn": f"{p.ship.speed_mps / KNOT_MPS:.0f}",
        "waveFromDeg": f"{180 - math.degrees(p.ship.waveHeading_rad):.0f}",
        "spotAft": f"{-p.ship.landingSpotOffset_m[0]:.0f}",
        "spotAbove": f"{-p.ship.landingSpotOffset_m[2]:.0f}",
        "riseFraction": percent(np.mean(sea.fractionRisingFasterThanLimit)),
        "spotVerticalRms": f"{math.sqrt(variances[:, quantities.index('spotVertical_m')].mean()):.2f}",
        "spotSpeedRms": f"{math.sqrt(variances[:, quantities.index('spotVerticalVelocity_mps')].mean()):.2f}",
        "rollRms": f"{math.degrees(math.sqrt(variances[:, quantities.index('roll_rad')].mean())):.1f}",
        "comparisonFloor": f"{100 * p.study.spectrumComparisonFloor:.0f}",
        "spectrumDifference": f"{math.ceil(100 * sea.largestSpectrumDifference)}",
        "peakMeasured": f"{sea.measuredPeak_radps:.3f}",
        "peakTarget": f"{sea.peakFrequency_radps:.3f}",
        "onBoardPeak": f"{sea.measuredOnBoardPeak_radps:.3f}",
        "onBoardPeakPredicted": f"{prediction.onBoardWavePeak_radps:.3f}",
        "binWidth": f"{sea.spectrumFrequency_radps[1] - sea.spectrumFrequency_radps[0]:.3f}",
        "motionDifferenceBound": f"{math.ceil(1000 * np.max(np.abs(rms_difference[index]))) / 10:.1f}",
        "largestStandardErrors": f"{math.ceil(10 * np.max(np.abs(rms_difference[index]) / rms_standard_error[index])) / 10:.1f}",
        "resolution": f"{components.recordFrequencyResolution_radps:.4f}",
        "slice200": f"{slice_widths[smallest]:.4f}",
        "sliceDefault": f"{slice_widths[default_slices]:.4f}",
        "spread200Waves": f"{spread[smallest, 0]:.1f}",
        "spread200Roll": f"{spread[smallest, 1]:.1f}",
        "spreadDefaultWaves": f"{spread[default_slices, 0]:.2f}",
        "spreadDefaultRoll": f"{spread[default_slices, 1]:.2f}",
        "fixed200Waves": f"{fixed[smallest, 0]:.2f}",
        "repeatMinutes": f"{repetition.period_s / 60:.0f}",
        "repeatMinutes200": f"{2 * math.pi / slice_widths[smallest] / 60:.0f}",
        "evenMatch": f"{repetition.evenMatch[at_period]:.2f}",
        "randomMatch": f"{repetition.randomMatch[at_period]:.2f}",
        "evenSurfaceCorrelation": f"{repetition.evenSurfaceCorrelationAtPeriod:.2f}".replace("-", "−"),
        "singleRecordHs": percent(prediction.recordSpread.waveElevation_m / 2),
        "singleRecordRoll": percent(prediction.recordSpread.roll_rad / 2),
        "hsCheckFailPercent": f"{100 * two_sided_exceedance(0.02, prediction.recordSpread.waveElevation_m / 2):.0f}",
        "rollCheckFailPercent": f"{100 * two_sided_exceedance(0.05, prediction.recordSpread.roll_rad / 2):.0f}",
        "fullSeaWaveSpread": f"{ratio[:, quantities.index('waveElevation_m')].std(ddof=1) / sea.predictedRecordSpread[quantities.index('waveElevation_m')]:.2f}",
        "fullSeaRollSpread": f"{ratio[:, quantities.index('roll_rad')].std(ddof=1) / sea.predictedRecordSpread[quantities.index('roll_rad')]:.2f}",
        "directionSeeds": f"{int(p.study.directionSeedCount)}",
        "roll1Scatter": f"{100 * scatter[direction_counts.index(1), roll_column]:.0f}",
        "rollDefaultScatter": f"{100 * scatter[direction_counts.index(int(p.sea.directionsPerSlice)), roll_column]:.0f}",
        "idealRollScatter": f"{100 * np.atleast_1d(directions.idealRecordScatter)[roll_column]:.0f}",
    }

    w = sea.spectrumFrequency_radps
    band = (w >= 0.3) & (w <= 2.0)
    target = np.interp(w[band], sea.targetFrequency_radps, sea.targetSpectrum_m2spr)
    lag_step = max(1, int(round(2.5 * p.study.sampleRate_Hz)))
    lags = slice(at_period % lag_step, None, lag_step)
    charts = {
        "spectrum": {"type": "line", "x": rounded(w[band], 4), "xLabel": "Frequency, rad/s", "yLabel": "Wave energy, m² s/rad",
                     "series": [{"name": "JONSWAP target", "y": rounded(target, 4)},
                                {"name": "Measured at a fixed point", "y": rounded(sea.meanFixedSpectrum_m2spr[band], 4)},
                                {"name": "Measured on the moving ship", "y": rounded(sea.meanOnBoardSpectrum_m2spr[band], 4)}], "height": 280},
        "motionTable": {"type": "table", "columns": ["Motion", "Predicted RMS", f"Simulated RMS, {seeds} records", "Difference"], "rows": rows},
        "directions": {"type": "line", "markers": True, "x": direction_counts, "xTicks": direction_counts, "xLabel": "Directions per frequency slice",
                       "yLabel": "Scatter between seas, %",
                       "series": [{"name": "Roll", "y": rounded(100 * scatter[:, roll_column], 1)},
                                  {"name": "Heave", "y": rounded(100 * scatter[:, direction_quantities.index("heave_m")], 1)}],
                       "references": [{"y": round(100 * float(np.atleast_1d(directions.idealRecordScatter)[roll_column]), 1),
                                       "label": "One 30-minute record of an ideal sea, roll"}], "height": 260},
        "components": {"type": "line", "logX": True, "markers": True, "x": slice_counts, "xTicks": slice_counts, "xLabel": "Frequency slices",
                       "yLabel": "Scatter, ideal sea = 1",
                       "series": [{"name": "Wave height", "y": rounded(spread[:, 0], 3)}, {"name": "Roll", "y": rounded(spread[:, 1], 3)}],
                       "references": [{"y": 1, "label": "Ideal sea"}], "height": 260},
        "repetition": {"type": "line", "x": rounded(repetition.lag_s[lags] / 60, 2), "xLabel": "Time lag, minutes",
                       "yLabel": "Match of the wave groups, 0 to 1", "yRange": [0, 1],
                       "series": [{"name": "Evenly spaced", "y": rounded(repetition.evenMatch[lags], 3)},
                                  {"name": "Randomly spaced", "y": rounded(repetition.randomMatch[lags], 3)}], "height": 260},
    }
    return numbers, charts, rows


def prediction_numbers(study, demo_parameters):
    p = study.parameters
    landing = demo_parameters.landing
    signals = list(study.signals)
    horizon = np.atleast_1d(study.horizon_s)
    at_descent = int(np.argmin(np.abs(horizon - landing.descentDuration_s)))
    sweep = np.atleast_1d(study.marginSweep)
    margins = [float(m.margin_mps) for m in sweep]
    chosen = margins.index(min(margins, key=lambda m: abs(m - landing.riseSpeedMargin_mps)))
    meeting_target = [m for m in sweep if m.successWhenPredictorAllows >= landing.allowedSuccessTarget]
    if not meeting_target or abs(meeting_target[0].margin_mps - landing.riseSpeedMargin_mps) > 1e-9:
        sys.exit("landing.riseSpeedMargin_mps is not the smallest swept margin that meets landing.allowedSuccessTarget; update the parameter")
    outcome = study.outcome
    error = 100 * np.atleast_2d(study.normalizedError)
    numbers = {
        "limit": f"{landing.touchdownSinkRateLimit_mps:.1f}",
        "descentSpeed": f"{landing.descentSpeed_mps:.1f}",
        "descentDuration": f"{landing.descentDuration_s:.0f}",
        "margin": f"{landing.riseSpeedMargin_mps:.1f}",
        "tiltLimit": f"{math.degrees(landing.deckTiltLimit_rad):.0f}",
        "tiltMargin": f"{math.degrees(landing.tiltMargin_rad):.0f}",
        "successTarget": f"{100 * landing.allowedSuccessTarget:.1f}",
        "aircraftMass": f"{demo_parameters.aircraft.mass_kg:.0f}",
        "hoverAbove": f"{demo_parameters.demo.hoverAbove_m:.0f}",
        "demoMinutes": f"{p.prediction.demoDuration_s / 60:.0f}",
        "drawnWaves": f"{int(demo_parameters.demo.drawnWaveCount)}",
        "decisionSpacing": f"{p.prediction.decisionSpacing_s:.1f}",
        "order": f"{int(p.prediction.order)}",
        "window": f"{p.prediction.window_s:.0f}",
        "horizon": f"{p.prediction.horizon_s:.0f}",
        "predictionSeeds": f"{int(p.prediction.seedCount)}",
        "successRandom": percent(outcome.successAtRandomTime),
        "successPredictor": percent(outcome.successWhenPredictorAllows),
        "allowedPercent": percent(outcome.fractionOfTimeAllowed, 0),
        "meanWait": f"{outcome.meanWait_s:.1f}",
        "longestWait": f"{math.ceil(max(m.meanWait_s for m in sweep) * 10) / 10:.1f}",
        "riseError": f"{error[at_descent, signals.index('riseSpeed_mps')]:.0f}",
        "heightError": f"{error[at_descent, signals.index('height_m')]:.0f}",
        "rollError": f"{error[at_descent, signals.index('roll_rad')]:.0f}",
        "offlineError": f"{100 * np.atleast_2d(study.offlineNormalizedError)[at_descent, signals.index('riseSpeed_mps')]:.0f}",
        "persistError": f"{100 * np.atleast_2d(study.persistenceNormalizedError)[at_descent, signals.index('riseSpeed_mps')]:.0f}",
    }
    rise = signals.index("riseSpeed_mps")
    edges = np.arange(-3, 3.01, 0.1)
    centers = (edges[:-1] + edges[1:]) / 2
    descent = float(landing.descentSpeed_mps)

    def share(values):
        counts, _ = np.histogram(np.clip(values, edges[0], edges[-1] - 1e-9), bins=edges)
        return 100 * counts / max(1, len(values))

    charts = {
        "closingSpeed": {"type": "line", "x": rounded(centers, 2), "xLabel": "Deck rise speed at touchdown, m/s", "yLabel": "Share of landings, %",
                         "series": [{"name": "At a random moment", "y": rounded(share(study.closingSpeedAtRandomTime_mps - descent), 2)},
                                    {"name": "When the predictor allows it", "y": rounded(share(study.closingSpeedWhenAllowed_mps - descent), 2)}],
                         "events": [{"x": float(landing.touchdownSinkRateLimit_mps) - descent, "label": "Fastest rise for a soft touchdown"}], "height": 260},
        "predictionError": {"type": "line", "x": rounded(horizon, 1), "xLabel": "How far ahead, s", "yLabel": "RMS error, % of the motion",
                            "series": [{"name": f"Fitted on the last {p.prediction.window_s:.0f} s", "y": rounded(error[:, rise], 1)},
                                       {"name": "Fitted once on an hour of data", "y": rounded(100 * np.atleast_2d(study.offlineNormalizedError)[:, rise], 1)},
                                       {"name": "Assume the deck keeps its speed", "y": rounded(100 * np.atleast_2d(study.persistenceNormalizedError)[:, rise], 1)}],
                            "height": 260},
        "marginTable": {"type": "table", "columns": ["Margin, m/s", "Allowed landings inside the limits", "Share of time a landing is allowed", "Average wait"],
                        "rows": [[f"{m.margin_mps:.1f}" + (" (chosen)" if i == chosen else ""), f"{percent(m.successWhenPredictorAllows, 2)}%",
                                  f"{percent(m.fractionOfTimeAllowed, 0)}%", f"{m.meanWait_s:.2f} s"] for i, m in enumerate(sweep)]},
    }
    return numbers, charts


METHOD_NAMES = {"hold": "Newest packet as received", "extrapolate": "Newest packet moved forward by its speed",
                "filterOnArrival": "Filter, packets applied on arrival", "filterAtTimestamp": "Filter, packets applied at their measurement time"}
TAIL_FREQUENCY = 2.5


def navigation_numbers(study, prediction_numbers_so_far):
    p = study.parameters
    nav = p.navigation
    methods = list(study.methods)
    hold, extrapolate, arrival, timestamp = (methods.index(m) for m in ("hold", "extrapolate", "filterOnArrival", "filterAtTimestamp"))
    configs = list(np.atleast_1d(study.configs))
    rms = np.asarray(study.rmsError)
    latency_rows = [i for i, c in enumerate(configs) if c.name == "latency"]
    loss_rows = [i for i, c in enumerate(configs) if c.name == "loss"]
    mean_latency = [float(configs[i].latencyBase_s + configs[i].latencyJitterMean_s) for i in latency_rows]
    losses = [float(configs[i].lossProbability) for i in loss_rows]
    slowest = latency_rows[int(np.argmax(mean_latency))]
    no_delay = latency_rows[int(np.argmin(mean_latency))]
    lossiest = loss_rows[int(np.argmax(losses))]
    cm = lambda metres: f"{100 * metres:.1f}"

    step = 1 / nav.processingRate_Hz
    samples_per_seed = round(nav.recordDuration_s / step) - round(nav.warmUp_s / step) + 1
    counts = np.asarray(study.ageShare) * nav.seedCount * samples_per_seed
    edges = np.asarray(study.ageBinEdges_s)
    age_rms = np.asarray(study.ageRmsError)
    fresh_limit = 0.3
    fresh = (edges[1:] <= fresh_limit + 1e-9) & (counts > 0)
    fresh_rms = math.sqrt(np.sum(counts[fresh] * age_rms[fresh, timestamp, 0] ** 2) / np.sum(counts[fresh]))
    one_second = int(np.argmin(np.abs(edges[:-1] - 1.0)))
    # Bins from the first with data up to the last of an unbroken run holding at least 50 samples (about
    # ten outages), and never the final bin, which collects every older age.
    shown = np.zeros(len(counts), dtype=bool)
    for k in range(int(np.argmax(counts > 0)), len(counts) - 1):
        if counts[k] < 50:
            break
        shown[k] = True

    model = study.model.height
    frequency = np.asarray(model.frequency_radps)
    tail = int(np.argmin(np.abs(frequency - TAIL_FREQUENCY)))
    width = frequency[1] - frequency[0]
    variance_differences = []
    for name, target in (("height", study.spectra.height_m2spr), ("lateral", study.spectra.lateral_m2spr)):
        m = getattr(study.model, name)
        row = np.atleast_2d(m.positionRow)
        modelled = (row @ np.asarray(m.stationaryCovariance) @ row.T).item()
        variance_differences.append(abs(modelled / (np.sum(target) * width) - 1))

    scale = study.noiseScale
    scales = list(np.atleast_1d(scale.scale))
    smallest = int(np.argmin(scales))
    fitted = scales.index(1)
    scaled_height = np.atleast_1d(scale.heightRmsError_m)
    scaled_rise = np.atleast_1d(scale.riseRmsError_mps)
    height_change = abs(scaled_height[smallest] / scaled_height[fitted] - 1)
    if scaled_rise[smallest] <= scaled_rise[fitted]:
        sys.exit("the noise-scale study no longer shows the rise speed error getting worse at small scales; rewrite that result")
    lateral = np.asarray(study.lateralRmsError)
    truth = np.atleast_1d(study.truthRms)
    link = study.link
    nees = float(study.meanNormalizedSquaredError)

    numbers = {
        "packetRate": f"{nav.packetRate_Hz:.0f}",
        "processingStep": f"{step:.2f}",
        "packetSpacing": f"{1 / nav.packetRate_Hz:.1f}",
        "latencyBaseMs": f"{1000 * nav.latencyBase_s:.0f}",
        "jitterMeanMs": f"{1000 * nav.latencyJitterMean_s:.0f}",
        "meanLatencyMs": f"{1000 * link.meanLatency_s:.0f}",
        "lossPercent": f"{100 * nav.lossProbability:.0f}",
        "outageMean": f"{nav.outageMeanDuration_s:.0f}",
        "outagesPerMinute": f"{nav.outageRate_perMinute:.0f}",
        "bufferSeconds": f"{nav.bufferDuration_s:.0f}",
        "lostPercent": percent(link.lostFraction),
        "reorderedPercent": percent(link.reorderedFraction, 2),
        "navSeeds": f"{int(nav.seedCount)}",
        "navMinutes": f"{nav.recordDuration_s / 60:.0f}",
        "modeCount": f"{int(nav.modeCount)}",
        "stateCount": f"{2 * int(nav.modeCount)}",
        "modelVarianceDiff": f"{math.ceil(100 * max(variance_differences))}",
        "truthHeightRms": f"{truth[0]:.2f}",
        "truthRiseRms": f"{truth[1]:.2f}",
        "holdHeightCm": cm(rms[0, hold, 0]),
        "extrapolateHeightCm": cm(rms[0, extrapolate, 0]),
        "arrivalHeightCm": cm(rms[0, arrival, 0]),
        "timestampHeightCm": cm(rms[0, timestamp, 0]),
        "timestampHeightPercent": f"{100 * rms[0, timestamp, 0] / truth[0]:.0f}",
        "timestampRiseCm": cm(rms[0, timestamp, 1]),
        "holdRiseCm": cm(rms[0, hold, 1]),
        "extrapolate99Cm": cm(np.atleast_1d(study.heightError99_m)[extrapolate]),
        "hold99Cm": cm(np.atleast_1d(study.heightError99_m)[hold]),
        "arrival99Cm": cm(np.atleast_1d(study.heightError99_m)[arrival]),
        "timestamp99Cm": cm(np.atleast_1d(study.heightError99_m)[timestamp]),
        "slowLatency": f"{max(mean_latency):.1f}",
        "defaultLatency": f"{nav.latencyBase_s + nav.latencyJitterMean_s:.1f}",
        "zeroLatencyCm": cm(rms[no_delay, timestamp, 0]),
        "slowArrivalCm": cm(rms[slowest, arrival, 0]),
        "slowHoldCm": cm(rms[slowest, hold, 0]),
        "slowTimestampCm": cm(rms[slowest, timestamp, 0]),
        "highLoss": f"{100 * max(losses):.0f}",
        "highLossCm": cm(rms[lossiest, timestamp, 0]),
        "freshAge": f"{fresh_limit:.1f}",
        "freshPercent": percent(np.sum(counts[fresh]) / np.sum(counts)),
        "freshTimestampMm": f"{1000 * fresh_rms:.0f}",
        "oneSecondTimestampCm": cm(age_rms[one_second, timestamp, 0]),
        "oneSecondHoldCm": cm(age_rms[one_second, hold, 0]),
        "nees": f"{nees:.2f}",
        "neesInverse": f"{1 / nees:.0f}",
        "tailFrequency": f"{TAIL_FREQUENCY:.1f}",
        "tailRatio": f"{np.asarray(model.fittedDensity)[tail] / np.asarray(model.targetDensity)[tail]:.0f}",
        "smallScale": f"{scales[smallest]:g}",
        "smallScaleNees": f"{np.atleast_1d(scale.meanNormalizedSquaredError)[smallest]:.2f}",
        "scaleHeightChange": f"{math.ceil(100 * height_change)}",
        "forecastHeightError": f"{100 * np.atleast_1d(study.forecastNormalizedError)[0]:.0f}",
        "forecastRiseError": f"{100 * np.atleast_1d(study.forecastNormalizedError)[1]:.0f}",
    }

    methods_order = [hold, extrapolate, arrival, timestamp]
    charts = {
        "navigationTable": {"type": "table", "columns": ["Method", "Height error, RMS", "Rise speed error, RMS", "Height error, 99th percentile", "Side-to-side error, RMS"],
                            "rows": [[METHOD_NAMES[methods[m]], f"{cm(rms[0, m, 0])} cm", f"{cm(rms[0, m, 1])} cm/s",
                                      f"{cm(np.atleast_1d(study.heightError99_m)[m])} cm", f"{cm(lateral[m, 0])} cm"] for m in methods_order]},
        "latency": {"type": "line", "markers": True, "x": mean_latency, "xTicks": mean_latency, "xLabel": "Average radio delay, s", "yLabel": "Height error, RMS, cm",
                    "series": [{"name": METHOD_NAMES[methods[m]], "y": rounded(100 * rms[latency_rows, m, 0], 2)} for m in (hold, arrival, timestamp)],
                    "events": [{"x": nav.latencyBase_s + nav.latencyJitterMean_s, "label": "Default link"}], "height": 280},
        "packetAge": {"type": "line", "logY": True, "x": rounded((edges[:-1] + edges[1:])[shown] / 2, 2), "xLabel": "Age of the newest packet, s",
                      "yLabel": "Height error, RMS, cm",
                      "series": [{"name": METHOD_NAMES[methods[m]], "y": rounded(100 * age_rms[shown, m, 0], 3)} for m in (hold, arrival, timestamp)], "height": 280},
        "forecastTable": {"type": "table", "columns": [f"Forecast {prediction_numbers_so_far['descentDuration']} s ahead", "Height error", "Rise speed error"],
                          "rows": [[f"Autoregressive model, last {prediction_numbers_so_far['window']} s (Part 2)", f"{prediction_numbers_so_far['heightError']}%", f"{prediction_numbers_so_far['riseError']}%"],
                                   ["Filter's deck model, over the radio link (Part 3)", f"{numbers['forecastHeightError']}%", f"{numbers['forecastRiseError']}%"]]},
    }
    return numbers, charts


def navigation_demo(navigation):
    links = np.atleast_1d(navigation.link)
    millimetres = lambda values: [int(round(1000 * v)) for v in np.ravel(values)]
    return {
        "meanLatency": rounded(navigation.meanLatency_s, 2),
        "links": [{"hold": millimetres(l.holdError_m), "filter": millimetres(l.filterError_m),
                   "age": [int(round(100 * a)) if math.isfinite(a) else -1 for a in np.ravel(l.newestAge_s)]} for l in links],
        "outages": [rounded(row, 2) for row in np.atleast_2d(navigation.outages_s)],
    }


def demo_data(demo, prediction, parameters):
    waves = demo.drawnWaves
    decisions = prediction.demo
    # The demo holds the first sea's decisions, whose predicted tilts are in the full list.
    tilts = np.asarray(prediction.decisions)[:np.size(decisions.time_s), 3]
    return {
        "time": rounded(demo.time_s, 2), "heave": rounded(demo.heave_m, 4), "roll": rounded(demo.roll_rad, 5), "pitch": rounded(demo.pitch_rad, 5),
        "spotHeight": rounded(demo.spotHeight_m, 3), "riseSpeed": rounded(demo.riseSpeed_mps, 3),
        "decisions": {"time": rounded(decisions.time_s, 2), "predictedRise": rounded(decisions.predictedRise_mps, 3),
                      "tilt": rounded(tilts, 4), "go": [bool(g) for g in np.ravel(decisions.go)]},
        "drawnWaves": {"amplitude": rounded(waves.amplitude_m, 4), "wavenumber": rounded(waves.wavenumber_radpm, 6),
                       "heading": rounded(waves.heading_rad, 5), "encounter": rounded(waves.encounter_radps, 5), "phase": rounded(waves.phase_rad, 5)},
        "navigation": navigation_demo(demo.navigation),
    }


def test_summary():
    """Count and total time of the last runAllTests run, which writes results/tests.txt."""
    lines = [line for line in Path("results/tests.txt").read_text().splitlines() if re.search(r"\b(PASS|FAIL)\b", line)]
    failed = [line for line in lines if "FAIL" in line]
    if failed:
        sys.exit("tests failed, fix them before exporting:\n" + "\n".join(failed))
    seconds = sum(float(m.group(1)) for line in lines for m in [re.search(r"\(([\d.]+) s\)", line)] if m)
    return {"testCount": str(len(lines)), "testSeconds": f"{10 * math.ceil(seconds / 10):.0f}"}


def fill(value, numbers):
    if isinstance(value, str):
        missing = set(re.findall(r"{(\w+)}", value)) - numbers.keys()
        if missing:
            sys.exit(f"template uses numbers the exporter does not compute: {', '.join(sorted(missing))}")
        return value.format(**numbers)
    if isinstance(value, list):
        return [fill(v, numbers) for v in value]
    if isinstance(value, dict):
        return {k: fill(v, numbers) for k, v in value.items()}
    return value


def main(site_folder, registry_path):
    demo = load("demo.mat", "demo")
    prediction = load("study_prediction.mat")
    numbers, charts, motion_rows = sea_numbers(load("study_sea.mat"), load("study_components.mat"), load("study_directions.mat"))
    more_numbers, more_charts = prediction_numbers(prediction, demo.parameters)
    numbers.update(more_numbers)
    navigation, navigation_charts = navigation_numbers(load("study_navigation.mat"), numbers)
    numbers.update(navigation)
    flights, flight_charts = landing_numbers(load("study_landing.mat"), load("study_seaStates.mat"))
    numbers.update(flights)
    reference = load("browser_reference.mat", "reference")
    numbers.update(test_summary())
    numbers["siteUrl"] = SITE_URL
    numbers["motionRows"] = "\n".join("| " + " | ".join(row) + " |" for row in motion_rows)
    charts.update(more_charts)
    charts.update(navigation_charts)
    charts.update(flight_charts)

    template = json.loads(Path("docs/page.template.json").read_text())
    for result in template["results"]:
        result["chart"] = charts[result["chart"].lstrip("@")]
    content = fill(template, numbers)
    landing = demo.parameters.landing
    data = {
        "content": content,
        "landing": {"limit": float(landing.touchdownSinkRateLimit_mps), "descentSpeed": float(landing.descentSpeed_mps),
                    "descentDuration": float(landing.descentDuration_s), "margin": float(landing.riseSpeedMargin_mps),
                    "hoverAbove": float(demo.parameters.demo.hoverAbove_m)},
        "demo": demo_data(demo, prediction, demo.parameters),
        "flight": flight_parameters(reference.parameters),
        "reference": reference_landings(reference),
    }
    target = Path(site_folder) / "data" / "ship-deck.json"
    target.write_text(json.dumps(data, separators=(",", ":"), ensure_ascii=False) + "\n")

    registry = json.loads(Path(registry_path).read_text())
    entry = next(project for project in registry["projects"] if project["slug"] == SLUG)
    entry.update({"summary": content["summary"], "coverAlt": content["coverAlt"], "tools": ["MATLAB"]})
    Path(registry_path).write_text(json.dumps(registry, indent=2, ensure_ascii=False) + "\n")

    Path("README.md").write_text(fill(Path("docs/README.template.md").read_text(), numbers))
    print(f"wrote {target} ({target.stat().st_size // 1024} KB) and README.md, and updated {SLUG} in {registry_path}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
