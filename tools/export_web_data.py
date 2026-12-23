"""Fills docs/page.template.json and docs/README.template.md with numbers, charts and the
interactive demo from the saved studies, and writes the project page's data file, its entry in
the site registry and README.md.

Run from the repository root after the studies and tests:
    python3 tools/export_web_data.py <site project folder> <site registry projects.json>
Every number on the page and in the README comes from results/; nothing is typed in by hand.
"""

import json
import math
import re
import sys
from pathlib import Path
from types import SimpleNamespace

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


def load_sea_results(sea, components, directions):
    settings = sea.parameters
    quantities = list(sea.quantities)
    variances = sea.variances
    seeds = len(sea.seeds)
    ratio = variances / sea.predictedVariances
    rms_difference = np.sqrt(ratio.mean(axis=0)) - 1
    rms_standard_error = ratio.std(axis=0, ddof=1) / math.sqrt(seeds) / 2
    shown = [
        "heave_m",
        "roll_rad",
        "pitch_rad",
        "spotVertical_m",
        "spotVerticalVelocity_mps",
        "spotLateral_m",
    ]
    labels = {
        "heave_m": ("Heave", "m", 1),
        "roll_rad": ("Roll", "°", 180 / math.pi),
        "pitch_rad": ("Pitch", "°", 180 / math.pi),
        "spotVertical_m": ("Spot height", "m", 1),
        "spotVerticalVelocity_mps": ("Spot vertical speed", "m/s", 1),
        "spotLateral_m": ("Spot side-to-side", "m", 1),
    }
    rows = []
    for name in shown:
        k = quantities.index(name)
        label, unit, scale = labels[name]
        rows.append(
            [
                f"{label}, {unit}",
                f"{math.sqrt(sea.predictedVariances[k]) * scale:#.3g}",
                f"{math.sqrt(variances[:, k].mean()) * scale:#.3g}",
                f"{signed_percent(rms_difference[k])} ± {percent(rms_standard_error[k])}%",
            ]
        )
    slice_counts = [int(c) for c in np.atleast_1d(components.sliceCounts)]
    slice_counts.index(int(settings.sea.frequencySlices))
    slice_counts.index(200)
    repetition = sea.repetition
    at_period = int(np.argmin(np.abs(repetition.lag_s - repetition.period_s)))
    direction_counts = [int(c) for c in np.atleast_1d(directions.directionCounts)]
    return SimpleNamespace(
        settings=settings,
        quantities=quantities,
        seeds=seeds,
        ratio=ratio,
        rows=rows,
        repetition=repetition,
        at_period=at_period,
        direction_counts=direction_counts,
    )


def spectrum_chart(sea):
    w = sea.spectrumFrequency_radps
    band = (w >= 0.3) & (w <= 2.0)
    target = np.interp(w[band], sea.targetFrequency_radps, sea.targetSpectrum_m2spr)
    return {
        "type": "line",
        "x": rounded(w[band], 4),
        "xLabel": "Rhythm of the waves, rad/s",
        "yLabel": "Wave energy, m² s/rad",
        "series": [
            {"name": "Published description", "y": rounded(target, 4)},
            {
                "name": "Measured at a fixed point",
                "y": rounded(sea.meanFixedSpectrum_m2spr[band], 4),
            },
            {
                "name": "Measured on the moving ship",
                "y": rounded(sea.meanOnBoardSpectrum_m2spr[band], 4),
            },
        ],
        "height": 280,
    }


def sea_numbers_for_text(results, sea, directions):
    prediction = sea.prediction
    direction_quantities = list(directions.quantities)
    roll_column = direction_quantities.index("roll_rad")
    scatter = 100 * np.atleast_2d(directions.longRunScatter)[:, roll_column]
    default_directions = int(results.settings.sea.directionsPerSlice)
    ideal_scatter = 100 * np.atleast_1d(directions.idealRecordScatter)[roll_column]

    def record_spread(quantity):
        column = results.quantities.index(quantity)
        return results.ratio[:, column].std(ddof=1) / sea.predictedRecordSpread[column]

    return {
        "waveCount": f"{int(results.settings.sea.frequencySlices * results.settings.sea.directionsPerSlice):,}",
        "frequencySlices": f"{int(results.settings.sea.frequencySlices):,}",
        "directionsPerSlice": f"{int(results.settings.sea.directionsPerSlice)}",
        "seedCount": f"{results.seeds}",
        "hsTarget": f"{results.settings.sea.significantWaveHeight_m:.2f}",
        "peakPeriod": f"{results.settings.sea.peakPeriod_s:.1f}",
        "peakEnhancement": f"{results.settings.sea.peakEnhancement:.1f}",
        "shipLength": f"{results.settings.ship.length_m:.0f}",
        "shipBeam": f"{results.settings.ship.beam_m:.0f}",
        "shipSpeedKn": f"{results.settings.ship.speed_mps / KNOT_MPS:.0f}",
        "waveFromDeg": f"{180 - math.degrees(results.settings.ship.waveHeading_rad):.0f}",
        "spotAft": f"{-results.settings.ship.landingSpotOffset_m[0]:.0f}",
        "spotAbove": f"{-results.settings.ship.landingSpotOffset_m[2]:.0f}",
        "riseFraction": percent(np.mean(sea.fractionRisingFasterThanLimit)),
        "comparisonFloor": f"{100 * results.settings.study.spectrumComparisonFloor:.0f}",
        "spectrumDifference": f"{math.ceil(100 * sea.largestSpectrumDifference)}",
        "peakMeasured": f"{sea.measuredPeak_radps:.3f}",
        "peakTarget": f"{sea.peakFrequency_radps:.3f}",
        "onBoardPeak": f"{sea.measuredOnBoardPeak_radps:.3f}",
        "onBoardPeakPredicted": f"{prediction.onBoardWavePeak_radps:.3f}",
        "binWidth": f"{sea.spectrumFrequency_radps[1] - sea.spectrumFrequency_radps[0]:.3f}",
        "repeatMinutes": f"{results.repetition.period_s / 60:.0f}",
        "fullSeaWaveSpread": f"{record_spread('waveElevation_m'):.2f}",
        "fullSeaRollSpread": f"{record_spread('roll_rad'):.2f}",
        "roll1Scatter": f"{scatter[results.direction_counts.index(1)]:.0f}",
        "rollDefaultScatter": f"{scatter[results.direction_counts.index(default_directions)]:.0f}",
        "idealRollScatter": f"{ideal_scatter:.0f}",
    }


def sea_numbers(sea, components, directions):
    results = load_sea_results(sea, components, directions)
    numbers = sea_numbers_for_text(results, sea, directions)
    lag_step = max(1, int(round(2.5 * results.settings.study.sampleRate_Hz)))
    slice(results.at_period % lag_step, None, lag_step)
    charts = {"spectrum": spectrum_chart(sea)}
    return (numbers, charts, results.rows)


def prediction_error_chart(study, settings, signals, horizon, error):
    rise = signals.index("riseSpeed_mps")
    return {
        "type": "line",
        "x": rounded(horizon, 1),
        "xLabel": "How far ahead, s",
        "yLabel": "Typical error, %",
        "series": [
            {
                "name": f"Learned from the last {settings.prediction.window_s:.0f} s",
                "y": rounded(error[:, rise], 1),
            },
            {
                "name": "Learned from another hour of sea",
                "y": rounded(100 * np.atleast_2d(study.offlineNormalizedError)[:, rise], 1),
            },
            {
                "name": "Assumes nothing changes",
                "y": rounded(100 * np.atleast_2d(study.persistenceNormalizedError)[:, rise], 1),
            },
        ],
        "height": 260,
    }


def prediction_numbers_for_text(study, demo_parameters, settings, landing, signals, horizon, error):
    at_descent = int(np.argmin(np.abs(horizon - landing.descentDuration_s)))
    outcome = study.outcome
    rise_speed = signals.index("riseSpeed_mps")
    offline_error = 100 * np.atleast_2d(study.offlineNormalizedError)[at_descent, rise_speed]
    persistence_error = (
        100 * np.atleast_2d(study.persistenceNormalizedError)[at_descent, rise_speed]
    )
    return {
        "limit": f"{landing.touchdownSinkRateLimit_mps:.1f}",
        "descentSpeed": f"{landing.descentSpeed_mps:.1f}",
        "descentDuration": f"{landing.descentDuration_s:.0f}",
        "margin": f"{landing.riseSpeedMargin_mps:.1f}",
        "tiltLimit": f"{math.degrees(landing.deckTiltLimit_rad):.0f}",
        "tiltMargin": f"{math.degrees(landing.tiltMargin_rad):.0f}",
        "successTarget": f"{100 * landing.allowedSuccessTarget:.1f}",
        "aircraftMass": f"{demo_parameters.aircraft.mass_kg:.0f}",
        "decisionSpacing": f"{settings.prediction.decisionSpacing_s:.1f}",
        "order": f"{int(settings.prediction.order)}",
        "window": f"{settings.prediction.window_s:.0f}",
        "horizon": f"{settings.prediction.horizon_s:.0f}",
        "predictionSeeds": f"{int(settings.prediction.seedCount)}",
        "successRandom": percent(outcome.successAtRandomTime),
        "successPredictor": percent(outcome.successWhenPredictorAllows),
        "allowedPercent": percent(outcome.fractionOfTimeAllowed, 0),
        "meanWait": f"{outcome.meanWait_s:.1f}",
        "riseError": f"{error[at_descent, rise_speed]:.0f}",
        "offlineError": f"{offline_error:.0f}",
        "persistError": f"{persistence_error:.0f}",
    }


def prediction_numbers(study, demo_parameters):
    settings = study.parameters
    landing = demo_parameters.landing
    signals = list(study.signals)
    horizon = np.atleast_1d(study.horizon_s)
    sweep = np.atleast_1d(study.marginSweep)
    margins = [float(m.margin_mps) for m in sweep]
    margins.index(min(margins, key=lambda m: abs(m - landing.riseSpeedMargin_mps)))
    meeting_target = [
        m for m in sweep if m.successWhenPredictorAllows >= landing.allowedSuccessTarget
    ]
    if (
        not meeting_target
        or abs(meeting_target[0].margin_mps - landing.riseSpeedMargin_mps) > 1e-09
    ):
        sys.exit(
            "landing.riseSpeedMargin_mps is not the smallest swept margin that meets landing.allowedSuccessTarget; update the parameter"
        )
    error = 100 * np.atleast_2d(study.normalizedError)
    numbers = prediction_numbers_for_text(
        study, demo_parameters, settings, landing, signals, horizon, error
    )
    edges = np.arange(-3, 3.01, 0.1)

    def share(values):
        counts, _ = np.histogram(np.clip(values, edges[0], edges[-1] - 1e-09), bins=edges)
        return 100 * counts / max(1, len(values))

    charts = {"predictionError": prediction_error_chart(study, settings, signals, horizon, error)}
    return (numbers, charts)


METHOD_NAMES = {
    "hold": "Trusts the newest message",
    "extrapolate": "Newest message, moved ahead by its speed",
    "filterOnArrival": "Filter without the time stamp",
    "filterAtTimestamp": "Filter with the time stamp",
}
TAIL_FREQUENCY = 2.5


def cm(metres):
    return f"{100 * metres:.1f}"


def load_navigation_results(study):
    settings = study.parameters
    nav = settings.navigation
    methods = list(study.methods)
    hold, extrapolate, arrival, timestamp = (
        methods.index(m) for m in ("hold", "extrapolate", "filterOnArrival", "filterAtTimestamp")
    )
    configs = list(np.atleast_1d(study.configs))
    rms = np.asarray(study.rmsError)
    latency_rows = [i for i, c in enumerate(configs) if c.name == "latency"]
    mean_latency = [
        float(configs[i].latencyBase_s + configs[i].latencyJitterMean_s) for i in latency_rows
    ]
    step = 1 / nav.processingRate_Hz
    samples_per_seed = round(nav.recordDuration_s / step) - round(nav.warmUp_s / step) + 1
    counts = np.asarray(study.ageShare) * nav.seedCount * samples_per_seed
    # Bins from the first with data up to the last of an unbroken run holding at least 50 samples
    # (about ten outages), and never the final bin, which collects every older age.
    shown = np.zeros(len(counts), dtype=bool)
    for k in range(int(np.argmax(counts > 0)), len(counts) - 1):
        if counts[k] < 50:
            break
        shown[k] = True
    model = study.model.height
    frequency = np.asarray(model.frequency_radps)
    width = frequency[1] - frequency[0]
    variance_differences = []
    for name, target in (
        ("height", study.spectra.height_m2spr),
        ("lateral", study.spectra.lateral_m2spr),
    ):
        m = getattr(study.model, name)
        row = np.atleast_2d(m.positionRow)
        modelled = (row @ np.asarray(m.stationaryCovariance) @ row.T).item()
        variance_differences.append(abs(modelled / (np.sum(target) * width) - 1))
    scale = study.noiseScale
    scales = list(np.atleast_1d(scale.scale))
    smallest = int(np.argmin(scales))
    fitted = scales.index(1)
    scaled_rise = np.atleast_1d(scale.riseRmsError_mps)
    if scaled_rise[smallest] <= scaled_rise[fitted]:
        sys.exit(
            "the noise-scale study no longer shows the rise speed error getting worse at small scales; rewrite that result"
        )
    return SimpleNamespace(
        nav=nav,
        methods=methods,
        hold=hold,
        extrapolate=extrapolate,
        arrival=arrival,
        timestamp=timestamp,
        rms=rms,
        latency_rows=latency_rows,
        mean_latency=mean_latency,
        step=step,
        counts=counts,
        model=model,
        frequency=frequency,
        variance_differences=variance_differences,
        scale=scale,
        scales=scales,
        smallest=smallest,
        fitted=fitted,
    )


def navigation_table_table(results, study):
    lateral = np.asarray(study.lateralRmsError)
    methods_order = [results.hold, results.extrapolate, results.arrival, results.timestamp]
    return {
        "type": "table",
        "columns": [
            "Method",
            "Typical height error",
            "Typical speed error",
            "Height error, worst 1%",
            "Typical sideways error",
        ],
        "rows": [
            [
                METHOD_NAMES[results.methods[m]],
                f"{cm(results.rms[0, m, 0])} cm",
                f"{cm(results.rms[0, m, 1])} cm/s",
                f"{cm(np.atleast_1d(study.heightError99_m)[m])} cm",
                f"{cm(lateral[m, 0])} cm",
            ]
            for m in methods_order
        ],
    }


def latency_chart(results):
    return {
        "type": "line",
        "markers": True,
        "x": results.mean_latency,
        "xTicks": results.mean_latency,
        "xLabel": "Average radio delay, s",
        "yLabel": "Typical height error, cm",
        "series": [
            {
                "name": METHOD_NAMES[results.methods[m]],
                "y": rounded(100 * results.rms[results.latency_rows, m, 0], 2),
            }
            for m in (results.hold, results.arrival, results.timestamp)
        ],
        "events": [
            {
                "x": results.nav.latencyBase_s + results.nav.latencyJitterMean_s,
                "label": "Normal radio",
            }
        ],
        "height": 280,
    }


def navigation_numbers_for_text(results, study):
    slowest = results.latency_rows[int(np.argmax(results.mean_latency))]
    edges = np.asarray(study.ageBinEdges_s)
    age_rms = np.asarray(study.ageRmsError)
    fresh_limit = 0.3
    fresh = (edges[1:] <= fresh_limit + 1e-09) & (results.counts > 0)
    fresh_rms = math.sqrt(
        np.sum(results.counts[fresh] * age_rms[fresh, results.timestamp, 0] ** 2)
        / np.sum(results.counts[fresh])
    )
    one_second = int(np.argmin(np.abs(edges[:-1] - 1.0)))
    tail = int(np.argmin(np.abs(results.frequency - TAIL_FREQUENCY)))
    scaled_height = np.atleast_1d(results.scale.heightRmsError_m)
    height_change = abs(scaled_height[results.smallest] / scaled_height[results.fitted] - 1)
    truth = np.atleast_1d(study.truthRms)
    link = study.link
    nees = float(study.meanNormalizedSquaredError)
    return {
        "packetRate": f"{results.nav.packetRate_Hz:.0f}",
        "processingStep": f"{results.step:.2f}",
        "latencyBaseMs": f"{1000 * results.nav.latencyBase_s:.0f}",
        "jitterMeanMs": f"{1000 * results.nav.latencyJitterMean_s:.0f}",
        "meanLatencyMs": f"{1000 * link.meanLatency_s:.0f}",
        "lossPercent": f"{100 * results.nav.lossProbability:.0f}",
        "outageMean": f"{results.nav.outageMeanDuration_s:.0f}",
        "outagesPerMinute": f"{results.nav.outageRate_perMinute:.0f}",
        "bufferSeconds": f"{results.nav.bufferDuration_s:.0f}",
        "lostPercent": percent(link.lostFraction),
        "reorderedPercent": percent(link.reorderedFraction, 2),
        "navSeeds": f"{int(results.nav.seedCount)}",
        "navMinutes": f"{results.nav.recordDuration_s / 60:.0f}",
        "modeCount": f"{int(results.nav.modeCount)}",
        "stateCount": f"{2 * int(results.nav.modeCount)}",
        "modelVarianceDiff": f"{math.ceil(100 * max(results.variance_differences))}",
        "truthHeightRms": f"{truth[0]:.2f}",
        "holdHeightCm": cm(results.rms[0, results.hold, 0]),
        "extrapolateHeightCm": cm(results.rms[0, results.extrapolate, 0]),
        "arrivalHeightCm": cm(results.rms[0, results.arrival, 0]),
        "timestampHeightCm": cm(results.rms[0, results.timestamp, 0]),
        "extrapolate99Cm": cm(np.atleast_1d(study.heightError99_m)[results.extrapolate]),
        "hold99Cm": cm(np.atleast_1d(study.heightError99_m)[results.hold]),
        "arrival99Cm": cm(np.atleast_1d(study.heightError99_m)[results.arrival]),
        "timestamp99Cm": cm(np.atleast_1d(study.heightError99_m)[results.timestamp]),
        "slowLatency": f"{max(results.mean_latency):.1f}",
        "slowArrivalCm": cm(results.rms[slowest, results.arrival, 0]),
        "slowTimestampCm": cm(results.rms[slowest, results.timestamp, 0]),
        "freshAge": f"{fresh_limit:.1f}",
        "freshPercent": percent(np.sum(results.counts[fresh]) / np.sum(results.counts)),
        "freshTimestampMm": f"{1000 * fresh_rms:.0f}",
        "oneSecondTimestampCm": cm(age_rms[one_second, results.timestamp, 0]),
        "nees": f"{nees:.2f}",
        "tailFrequency": f"{TAIL_FREQUENCY:.1f}",
        "tailRatio": f"{np.asarray(results.model.fittedDensity)[tail] / np.asarray(results.model.targetDensity)[tail]:.0f}",
        "smallScale": f"{results.scales[results.smallest]:g}",
        "smallScaleNees": f"{np.atleast_1d(results.scale.meanNormalizedSquaredError)[results.smallest]:.2f}",
        "scaleHeightChange": f"{math.ceil(100 * height_change)}",
        "forecastRiseError": f"{100 * np.atleast_1d(study.forecastNormalizedError)[1]:.0f}",
    }


def navigation_numbers(study, prediction_numbers_so_far):
    results = load_navigation_results(study)
    numbers = navigation_numbers_for_text(results, study)
    charts = {
        "navigationTable": navigation_table_table(results, study),
        "latency": latency_chart(results),
    }
    return (numbers, charts)


def millimetres(values):
    return [int(round(1000 * v)) for v in np.ravel(values)]


def navigation_demo(navigation):
    links = np.atleast_1d(navigation.link)
    return {
        "meanLatency": rounded(navigation.meanLatency_s, 2),
        "links": [
            {
                "hold": millimetres(l.holdError_m),
                "filter": millimetres(l.filterError_m),
                "age": [
                    int(round(100 * a)) if math.isfinite(a) else -1 for a in np.ravel(l.newestAge_s)
                ],
            }
            for l in links
        ],
        "outages": [rounded(row, 2) for row in np.atleast_2d(navigation.outages_s)],
    }


def demo_data(demo, prediction, parameters):
    waves = demo.drawnWaves
    decisions = prediction.demo
    tilts = np.asarray(prediction.decisions)[: np.size(decisions.time_s), 3]
    return {
        "time": rounded(demo.time_s, 2),
        "heave": rounded(demo.heave_m, 4),
        "roll": rounded(demo.roll_rad, 5),
        "pitch": rounded(demo.pitch_rad, 5),
        "spotHeight": rounded(demo.spotHeight_m, 3),
        "riseSpeed": rounded(demo.riseSpeed_mps, 3),
        "decisions": {
            "time": rounded(decisions.time_s, 2),
            "predictedRise": rounded(decisions.predictedRise_mps, 3),
            "tilt": rounded(tilts, 4),
            "go": [bool(g) for g in np.ravel(decisions.go)],
        },
        "drawnWaves": {
            "amplitude": rounded(waves.amplitude_m, 4),
            "wavenumber": rounded(waves.wavenumber_radpm, 6),
            "heading": rounded(waves.heading_rad, 5),
            "encounter": rounded(waves.encounter_radps, 5),
            "phase": rounded(waves.phase_rad, 5),
        },
        "navigation": navigation_demo(demo.navigation),
    }


def test_summary():
    """Count and total time of the last runAllTests run, which writes results/tests.txt."""
    lines = [
        line
        for line in Path("results/tests.txt").read_text().splitlines()
        if re.search("\\b(PASS|FAIL)\\b", line)
    ]
    failed = [line for line in lines if "FAIL" in line]
    if failed:
        sys.exit("tests failed, fix them before exporting:\n" + "\n".join(failed))
    seconds = sum(
        float(m.group(1)) for line in lines for m in [re.search("\\(([\\d.]+) s\\)", line)] if m
    )
    return {"testCount": str(len(lines)), "testSeconds": f"{10 * math.ceil(seconds / 10):.0f}"}


def fill(value, numbers):
    if isinstance(value, str):
        missing = set(re.findall("{(\\w+)}", value)) - numbers.keys()
        if missing:
            sys.exit(
                f"template uses numbers the exporter does not compute: {', '.join(sorted(missing))}"
            )
        return value.format(**numbers)
    if isinstance(value, list):
        return [fill(v, numbers) for v in value]
    if isinstance(value, dict):
        return {k: fill(v, numbers) for k, v in value.items()}
    return value


def page_data(demo, prediction, numbers, template):
    reference = load("browser_reference.mat", "reference")
    content = fill(template, numbers)
    landing = demo.parameters.landing
    return {
        "content": content,
        "landing": {
            "limit": float(landing.touchdownSinkRateLimit_mps),
            "descentSpeed": float(landing.descentSpeed_mps),
            "descentDuration": float(landing.descentDuration_s),
            "margin": float(landing.riseSpeedMargin_mps),
            "hoverAbove": float(demo.parameters.demo.hoverAbove_m),
        },
        "demo": demo_data(demo, prediction, demo.parameters),
        "flight": flight_parameters(reference.parameters),
        "reference": reference_landings(reference),
    }


def write_page(site_folder, registry_path, data, numbers):
    content = data["content"]
    target = Path(site_folder) / "data" / "ship-deck.json"
    target.write_text(json.dumps(data, separators=(",", ":"), ensure_ascii=False) + "\n")
    registry = json.loads(Path(registry_path).read_text())
    entry = next(project for project in registry["projects"] if project["slug"] == SLUG)
    entry.update(
        {"summary": content["summary"], "coverAlt": content["coverAlt"], "tools": ["MATLAB"]}
    )
    Path(registry_path).write_text(json.dumps(registry, indent=2, ensure_ascii=False) + "\n")
    Path("README.md").write_text(fill(Path("docs/README.template.md").read_text(), numbers))
    print(
        f"wrote {target} ({target.stat().st_size // 1024} KB) and README.md, and updated {SLUG} in {registry_path}"
    )


def main(site_folder, registry_path):
    demo = load("demo.mat", "demo")
    prediction = load("study_prediction.mat")
    numbers, charts, motion_rows = sea_numbers(
        load("study_sea.mat"), load("study_components.mat"), load("study_directions.mat")
    )
    more_numbers, more_charts = prediction_numbers(prediction, demo.parameters)
    numbers.update(more_numbers)
    navigation, navigation_charts = navigation_numbers(load("study_navigation.mat"), numbers)
    numbers.update(navigation)
    flights, flight_charts = landing_numbers(load("study_landing.mat"), load("study_seaStates.mat"))
    numbers.update(flights)
    numbers.update(test_summary())
    numbers["siteUrl"] = SITE_URL
    numbers["motionRows"] = "\n".join("| " + " | ".join(row) + " |" for row in motion_rows)
    charts.update(more_charts)
    charts.update(navigation_charts)
    charts.update(flight_charts)
    template = json.loads(Path("docs/page.template.json").read_text())
    for result in template["results"]:
        result["chart"] = charts[result["chart"].lstrip("@")]
    data = page_data(demo, prediction, numbers, template)
    write_page(site_folder, registry_path, data, numbers)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
