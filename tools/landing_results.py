"""Numbers, charts and browser parameters for the landing flights (Part 4) of the ship page."""
import math
import sys

import numpy as np

NAMES = {"steadyDescent": "Steady descent, deck ignored", "predictOnly": "Steady descent, predictor picks the moment",
         "follow": "Follows the deck", "followLevel": "Follows the deck and levels out", "complete": "Follows, levels out and waits for the predictor"}


def rounded(values, digits):
    return [None if not math.isfinite(v) else round(float(v), digits) for v in np.ravel(values)]


def share(mask):
    return 100 * np.count_nonzero(mask) / np.size(mask)


def landing_numbers(landing, seas):
    p = landing.parameters
    limits = p.landing
    flights = {name: getattr(landing.flights, name) for name in landing.names}
    if any(not np.all(f.landed) for f in flights.values()):
        sys.exit("some flights did not land; the text says every flight touches down")
    inside = {name: share(f.inLimits.astype(bool)) for name, f in flights.items()}
    if inside["predictOnly"] > inside["steadyDescent"] + 2:
        sys.exit("prediction alone now helps; rewrite that result")
    failures = lambda f: (share(f.closingSpeed_mps > limits.touchdownSinkRateLimit_mps), share(f.tilt_rad > limits.deckTiltLimit_rad),
                          share(f.slidingSpeed_mps > limits.slidingSpeedLimit_mps), share(f.offset_m > limits.positionLimit_m))
    p99 = {name: np.percentile(f.closingSpeed_mps, 99) for name, f in flights.items()}
    heights = np.asarray(p.landingStudy.levelHeightSweep_m)
    sweep = list(np.atleast_1d(landing.levelSweep))
    tilt = [share(f.tilt_rad > limits.deckTiltLimit_rad) for f in sweep]
    sliding = [share(f.slidingSpeed_mps > limits.slidingSpeedLimit_mps) for f in sweep]
    waves = np.asarray(seas.waveHeight_m)
    in_limits = 100 * np.asarray(seas.inLimits) / seas.flightsPerHeight
    at = lambda h, column: in_limits[int(np.argmin(np.abs(waves - h))), column]
    a, g, w, c = p.aircraft, p.guidance, p.wind, p.control
    numbers = {
        "flightCount": f"{flights['complete'].landed.size}", "flightSeas": f"{int(p.landingStudy.seedCount)}", "flightsPerSea": f"{int(p.landingStudy.landingsPerSea)}",
        "steadyInside": f"{inside['steadyDescent']:.0f}", "predictOnlyInside": f"{inside['predictOnly']:.0f}", "followInside": f"{inside['follow']:.0f}",
        "followLevelInside": f"{inside['followLevel']:.0f}", "completeInside": f"{inside['complete']:.0f}",
        "steadyClosing99": f"{p99['steadyDescent']:.1f}", "completeClosing99": f"{p99['complete']:.1f}",
        "followTiltFail": f"{failures(flights['follow'])[1]:.0f}", "levelTiltFail": f"{failures(flights['followLevel'])[1]:.0f}",
        "levelSlideFail": f"{failures(flights['followLevel'])[2]:.0f}",
        "completeOffset": f"{np.median(flights['complete'].offset_m) * 100:.0f}", "completeTime": f"{np.median(flights['complete'].duration_s):.1f}",
        "completeLongest": f"{np.max(flights['complete'].duration_s):.0f}", "completeAborts": f"{int(np.sum(flights['complete'].aborts))}",
        "slidingLimit": f"{limits.slidingSpeedLimit_mps}", "positionLimit": f"{limits.positionLimit_m:.0f}",
        "levelHeightCm": f"{100 * g.levelHeight_m:.0f}", "approachSpeed": f"{g.descentSpeed_mps:.1f}", "touchdownSpeed": f"{g.touchdownSpeed_mps:.1f}",
        "windSpeed": f"{w.meanSpeed_mps:.0f}", "thrustToWeight": f"{a.maxThrustToWeight}", "controlRate": f"{1 / c.step_s:.0f}",
        "ownError": f"{100 * c.ownPositionError_m:.0f}", "gustPercent": f"{100 * w.turbulenceIntensity:.0f}",
        "heavyWaves": f"{waves[-2]:.0f}", "heavyFollow": f"{in_limits[-2, 0]:.0f}", "heavyComplete": f"{in_limits[-2, 1]:.0f}",
        "hugeWaves": f"{waves[-1]:.0f}", "hugeFollow": f"{in_limits[-1, 0]:.0f}", "hugeComplete": f"{in_limits[-1, 1]:.0f}",
        "designFollow": f"{at(3.25, 0):.0f}", "designComplete": f"{at(3.25, 1):.0f}",
        "seaStateFlights": f"{int(seas.flightsPerHeight)}",
    }
    order = ["steadyDescent", "predictOnly", "follow", "followLevel", "complete"]
    bins = np.arange(0, 3.61, 0.15)
    histogram = lambda values: rounded(100 * np.histogram(np.clip(values, 0, 3.59), bins=bins)[0] / values.size, 1)
    charts = {
        "strategyTable": {"type": "table", "columns": ["Strategy", "Inside every limit", "Closing too fast", "Tilted too far", "Sliding too fast"],
                          "rows": [[NAMES[n], f"{inside[n]:.0f}%"] + [f"{value:.0f}%" for value in failures(flights[n])[:3]] for n in order]},
        "touchdownSpeed": {"type": "line", "x": rounded((bins[:-1] + bins[1:]) / 2, 3), "xLabel": "Closing speed at touchdown, m/s", "yLabel": "Share of landings, %", "digits": 1,
                           "series": [{"name": NAMES["steadyDescent"], "y": histogram(flights["steadyDescent"].closingSpeed_mps)}, {"name": NAMES["complete"], "y": histogram(flights["complete"].closingSpeed_mps)}],
                           "events": [{"x": float(limits.touchdownSinkRateLimit_mps), "label": "Limit"}], "height": 260},
        "levelHeight": {"type": "line", "markers": True, "x": rounded(100 * heights, 0), "xTicks": rounded(100 * heights, 0), "xLabel": "Height where it stops leaning, cm", "yLabel": "Share of landings, %", "digits": 1, "xDigits": 0,
                        "series": [{"name": "Tilted too far", "y": rounded(tilt, 1)}, {"name": "Sliding too fast", "y": rounded(sliding, 1)}], "height": 260},
        "seaStates": {"type": "line", "markers": True, "x": rounded(waves, 2), "xTicks": rounded(waves, 2), "xLabel": "Significant wave height, m", "yLabel": "Landings inside every limit, %", "digits": 0,
                      "series": [{"name": NAMES["followLevel"], "y": rounded(in_limits[:, 0], 1)}, {"name": NAMES["complete"], "y": rounded(in_limits[:, 1], 1)}],
                      "yRange": [40, 100], "yTicks": [40, 60, 80, 100], "height": 260},
    }
    return numbers, charts


def flight_parameters(p):
    a, w, g, c, l = p.aircraft, p.wind, p.guidance, p.control, p.landing
    heading = p.ship.waveHeading_rad
    return {
        "gravity": p.environment.gravity_mps2, "mass": a.mass_kg, "inertia": list(map(float, a.inertia_kgm2)), "armOffset": a.armOffset_m, "rotorRadius": a.rotorRadius_m,
        "rotorLag": a.rotorLag_s, "yawTorquePerThrust": a.yawTorquePerThrust_m, "maxThrustToWeight": a.maxThrustToWeight, "dragArea": a.dragArea_m2, "skidHeight": a.skidHeight_m,
        "airDensity": w.airDensity_kgpm3, "windDirection": [round(math.cos(heading), 6), round(math.sin(heading), 6)], "shipSpeed": round(p.ship.speed_mps, 6),
        "windSpeed": w.meanSpeed_mps, "turbulenceIntensity": w.turbulenceIntensity, "gustLength": [w.lengthHorizontal_m, w.lengthHorizontal_m, w.lengthVertical_m],
        "wakeFactor": w.wakeFactor, "wakeHeight": w.wakeHeight_m, "step": c.step_s, "spotRest": list(map(float, p.ship.landingSpotOffset_m)),
        "gains": {"position": c.positionGain_radps, "velocity": c.velocityGain_radps, "integral": c.integralGain_radps2, "height": c.heightGain_radps, "verticalSpeed": c.verticalSpeedGain_radps,
                  "integralLimit": c.integralLimit_mps2, "attitude": c.attitudeGain_radps, "rate": c.rateGain_radps, "maxTilt": c.maxTilt_rad, "maxVerticalAcceleration": c.maxVerticalAcceleration_mps2},
        "guidance": {"hoverAbove": g.hoverAbove_m, "descentSpeed": g.descentSpeed_mps, "flareHeight": g.flareHeight_m, "touchdownSpeed": g.touchdownSpeed_mps, "levelHeight": g.levelHeight_m},
        "limits": {"closing": l.touchdownSinkRateLimit_mps, "sliding": l.slidingSpeedLimit_mps, "offset": l.positionLimit_m, "tilt": l.deckTiltLimit_rad}, "tiltMargin": l.tiltMargin_rad,
    }


def reference_landings(reference):
    return {"start": rounded(reference.start_s, 2),
            **{name: {"duration": rounded(getattr(reference, name).duration_s, 4), "closing": rounded(getattr(reference, name).closingSpeed_mps, 5), "tilt": rounded(getattr(reference, name).tilt_rad, 5)}
               for name in ("steadyDescent", "followLevel")}}
