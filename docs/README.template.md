# Autonomous VTOL Landing on a Ship Deck in Heavy Seas

An unmanned aircraft lands on the flight deck of a frigate in sea state 5. The landing spot rises faster than the aircraft's {limit} m/s touchdown limit {riseFraction}% of the time, so the aircraft has to predict the deck's motion, wait for a calm moment and descend inside deck-relative limits, or abort.

The project is built in four parts, each checked before the next is built on it:

1. **Sea and ship** (done): irregular, short-crested waves, ship heave, roll and pitch, and the motion of the landing spot.
2. **Deck-motion prediction and landing decisions** (done): forecasts from noisy ship sensor data, and the choice of when to commit.
3. **Deck state from delayed, lossy ship data** (done): a Kalman filter that applies each radio packet at its measurement time.
4. **Flying the landing** (done): a quadrotor in wind and gusts that follows the deck from the radio data, levels out, and aborts when the forecast turns bad.

Project page: {siteUrl}

## Part 4: Flying the Landing

A {aircraftMass} kg quadrotor with rotor lag, thrust limits, drag, Dryden gusts and ground effect flies {flightCount} landings per strategy ({flightSeas} seas, {flightsPerSea} landings each).

| Strategy | Inside every limit |
|---|---|
| Steady descent, deck ignored | {steadyInside}% |
| Steady descent, predictor picks the moment | {predictOnlyInside}% |
| Follows the deck | {followInside}% |
| Follows the deck and levels out | {followLevelInside}% |
| Follows, levels out and waits for the predictor | {completeInside}% |

- The predictor pays off in heavier seas: {heavyFollow}% to {heavyComplete}% at {heavyWaves} m waves, {hugeFollow}% to {hugeComplete}% at {hugeWaves} m.
- 99% of landings close at {completeClosing99} m/s or less with the full strategy, against {steadyClosing99} m/s for a steady descent.

## Part 3: Knowing Where the Deck Is from Delayed Radio Data

The ship sends the landing spot's height, rise speed, side-to-side position and side-to-side speed {packetRate} times a second, each packet stamped with its measurement time. Latency is {latencyBaseMs} ms plus an exponential delay with mean {jitterMeanMs} ms, so packets can arrive out of order. {lossPercent}% of packets are lost independently, and outages start as a Poisson process at {outagesPerMinute} per minute with exponential durations of mean {outageMean} s. Over {navSeeds} seas of {navMinutes} minutes, {lostPercent}% of packets were lost and {reorderedPercent}% arrived after a newer one.

The filter's deck model is {modeCount} lightly damped second-order oscillators per axis ({stateCount} states), with frequencies spread across the band where the deck spectrum holds at least 1% of its peak and strengths fitted to the spectrum by nonnegative least squares. Its variance matches the spectrum's within {modelVarianceDiff}%. It is discretized exactly with Van Loan's method at the {processingStep} s processing step. A packet that arrives after newer ones is inserted at its measurement time and every later packet is applied again, packets more than {bufferSeconds} s older than the newest are dropped, and the estimate is predicted forward to the present.

Height error against the true motion (RMS {truthHeightRms} m), default link:

| Method | Height RMS | Height 99th percentile |
|---|---|---|
| Newest packet as received | {holdHeightCm} cm | {hold99Cm} cm |
| Newest packet moved forward by its speed | {extrapolateHeightCm} cm | {extrapolate99Cm} cm |
| Filter, packets applied on arrival | {arrivalHeightCm} cm | {arrival99Cm} cm |
| Filter, packets applied at their measurement time | {timestampHeightCm} cm | {timestamp99Cm} cm |

- At {slowLatency} s average delay: {slowTimestampCm} cm for the filter that uses measurement times, {slowArrivalCm} cm for the one that applies packets on arrival.
- {freshPercent}% of the time the newest packet is under {freshAge} s old, and the filter's error is then {freshTimestampMm} mm RMS. One second into an outage it is {oneSecondTimestampCm} cm.
- The filter overstates its own variance: squared error over reported variance averages {nees}. The model's spectrum falls as frequency to the minus fourth power above each oscillator and holds {tailRatio} times the deck's energy at {tailFrequency} rad/s. Scaling its process noise by {smallScale} brings the ratio to {smallScaleNees} but changes the height error by at most {scaleHeightChange}% and worsens rise speed, so the fitted model stays.
- Forecasting {descentDuration} s ahead, the filter's model gives {forecastRiseError}% rise speed error against {riseError}% for Part 2's autoregressive model, which therefore keeps making the landing decision.

## Part 2: Predicting the Deck and Choosing When to Land

Every {decisionSpacing} s, an autoregressive model of order {order} is fitted by least squares to the last {window} s of noisy measurements (2 Hz) of the landing spot's height and rise speed and the ship's roll and pitch, and run forward {horizon} s. The aircraft commits only if the predicted rise speed {descentDuration} s ahead, at touchdown, leaves a {margin} m/s margin under the {limit} m/s closing-speed limit (its own descent is {descentSpeed} m/s) and the predicted deck tilt leaves {tiltMargin}° under {tiltLimit}°.

Over {predictionSeeds} thirty-minute seas, every forecast scored only against motion the fit never saw:

- Landings inside the limits: {successRandom}% at a random moment, {successPredictor}% when the predictor allows it. A landing is allowed {allowedPercent}% of the time and the average wait is {meanWait} s.
- RMS forecast error of rise speed at {descentDuration} s: {riseError}% of its RMS with the sliding window, {offlineError}% for the same model fitted once on an hour of another sea, {persistError}% for assuming the deck keeps its speed.
- The margin is the smallest swept value that keeps {successTarget}% of allowed landings inside the limits.

Until Part 4, the descent is a fixed profile that touches down exactly {descentDuration} s after committing.

## Part 1: Sea and Ship

**Sea.** {waveCount} waves: {frequencySlices} frequency slices of the JONSWAP spectrum (significant wave height {hsTarget} m, peak period {peakPeriod} s, peak enhancement {peakEnhancement}), each split into {directionsPerSlice} equal-energy direction bands of a cosine-squared spread. Each wave has a random frequency inside its slice, a random direction inside its band, a random phase and a Rayleigh-distributed amplitude, so the surface is a Gaussian random process that never repeats.

**Ship.** A box-shaped hull {shipLength} m long and {shipBeam} m wide, pushed toward the average height and slope of the water under it, with a second-order response in heave, roll and pitch. The ship sails at {shipSpeedKn} kn with the mean wave direction {waveFromDeg}° off the bow, and each wave is felt at its encounter frequency. The landing spot is {spotAft} m aft of and {spotAbove} m above the center of gravity.

**Checks against the spectrum,** over {seedCount} thirty-minute records:

| Motion | Predicted RMS | Simulated RMS | Difference |
|---|---|---|---|
{motionRows}

- The averaged wave spectrum is within {spectrumDifference}% of the target wherever the target holds at least {comparisonFloor}% of its peak, and peaks at {peakMeasured} rad/s against {peakTarget} rad/s.
- On board, the spectrum peaks at {onBoardPeak} rad/s against {onBoardPeakPredicted} rad/s predicted from the encounter-frequency spectrum (bins {binWidth} rad/s wide).
- Record-to-record scatter is {fullSeaWaveSpread} (wave height) and {fullSeaRollSpread} (roll) times that of an ideal Gaussian sea.
- With one direction per slice, the standard deviation of roll's long-run variance between seas was {roll1Scatter}%. With {directionsPerSlice} it is {rollDefaultScatter}%, against {idealRollScatter}% for one thirty-minute record of an ideal sea.
- With evenly spaced frequencies the wave groups would repeat every {repeatMinutes} minutes. Random spacing removes the repeat.

**What the model leaves out:** the hull is a box, there is no yaw, surge or sway, roll damping is linear, and waves are linear in deep water. The radio link's delays, losses and outages are random draws from simple distributions, not a model of a particular radio.

## Running It

Written for MATLAB R2019b or later. It needs no toolboxes.

```matlab
cd tests
runAllTests              % {testCount} tests, about {testSeconds} s
cd ..
addpath scripts
runStudy('prediction')   % about 6 minutes, writes results/study_prediction.mat
runStudy('navigation')   % about 6 minutes, writes results/study_navigation.mat
runStudy('landing')      % about 40 minutes
runStudy('seaStates')    % about 60 minutes
runStudy('demo')         % under a minute, writes results/demo.mat
runStudy('sea')          % about 15 minutes
runStudy('directions')   % about 5 minutes
runStudy('components')   % about 10 minutes
```

Then `python3 tools/export_web_data.py <site project folder> <site projects.json>` writes the page data and this README from the saved results.

All parameters, with units in their names, are in `+shipland/defaultParameters.m`. Random numbers come from L'Ecuyer's MRG32k3a generator in `+shipland/+random`, so a seed always gives the same sea.

## Repository Layout

```
+shipland/defaultParameters.m      every tunable value
+shipland/validateParameters.m     range checks with messages that name the parameter
+shipland/+random/                 MRG32k3a generator, seeded streams and substreams
+shipland/+sea/                    JONSWAP spectrum, directional spreading, wave synthesis, encounter frequency
+shipland/+ship/                   response operators, ship motion, landing-spot kinematics
+shipland/+predict/                sensor model, autoregressive fit and forecast
+shipland/+nav/                    deck spectra, oscillator model, Van Loan tables, radio link, estimators
+shipland/+aircraft/               quadrotor dynamics, flight control, guidance and landings
+shipland/+analysis/               spectral prediction, Welch spectrum, studies, demo export
scripts/runStudy.m                 runs a study and saves results/study_<name>.mat
tests/                             runAllTests and one file per test
tools/export_web_data.py           page data and README from the saved results
```

## References

- K. Hasselmann et al., Measurements of wind-wave growth and swell decay during the Joint North Sea Wave Project (JONSWAP), 1973.
- M. J. Tucker, P. G. Challenor and D. J. T. Carter, Numerical simulation of a random sea: a common error and its effect upon wave group statistics, Applied Ocean Research 6(2), 1984.
- P. L'Ecuyer, Good parameters and implementations for combined multiple recursive random number generators, Operations Research 47(1), 1999.
- US Army Corps of Engineers, Directional wave spectra using cosine-squared and cosine 2s spreading functions, CETN-I-28, 1985.
- R. E. Kalman, A new approach to linear filtering and prediction problems, Journal of Basic Engineering 82(1), 1960.
- C. F. Van Loan, Computing integrals involving the matrix exponential, IEEE Transactions on Automatic Control 23(3), 1978.
