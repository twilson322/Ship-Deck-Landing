# Autonomous VTOL Landing on a Ship Deck in Heavy Seas

An unmanned aircraft lands on the flight deck of a frigate in sea state 5. The landing spot rises faster than the aircraft's 1.5 m/s touchdown limit 5.5% of the time, so the aircraft has to predict the deck's motion, wait for a calm moment and descend inside deck-relative limits, or abort.

The project is built in four parts, each checked before the next is built on it:

1. **Sea and ship** (done): irregular, short-crested waves, ship heave, roll and pitch, and the motion of the landing spot.
2. **Deck-motion prediction and landing decisions** (done): forecasts from noisy ship sensor data, and the choice of when to commit.
3. **Deck state from delayed, lossy ship data** (done): a Kalman filter that applies each radio packet at its measurement time.
4. **Flying the landing** (done): a quadrotor in wind and gusts that follows the deck from the radio data, levels out, and aborts when the forecast turns bad.

Project page: https://whoistristanwilson.com/ship-deck-landing/

## Part 4: Flying the Landing

A 40 kg quadrotor with rotor lag, thrust limits, drag, Dryden gusts and ground effect flies 400 landings per strategy (20 seas, 20 landings each).

| Strategy | Inside every limit |
|---|---|
| Steady descent, deck ignored | 51% |
| Steady descent, predictor picks the moment | 50% |
| Follows the deck | 85% |
| Follows the deck and levels out | 95% |
| Follows, levels out and waits for the predictor | 94% |

- The predictor pays off in heavier seas: 82% to 93% at 5 m waves, 82% to 92% at 6 m.
- 99% of landings close at 0.8 m/s or less with the full strategy, against 3.3 m/s for a steady descent.

## Part 3: Knowing Where the Deck Is from Delayed Radio Data

The ship sends the landing spot's height, rise speed, side-to-side position and side-to-side speed 10 times a second, each packet stamped with its measurement time. Latency is 80 ms plus an exponential delay with mean 20 ms, so packets can arrive out of order. 2% of packets are lost independently, and outages start as a Poisson process at 1 per minute with exponential durations of mean 1 s. Over 10 seas of 5 minutes, 3.8% of packets were lost and 0.42% arrived after a newer one.

The filter's deck model is 16 lightly damped second-order oscillators per axis (32 states), with frequencies spread across the band where the deck spectrum holds at least 1% of its peak and strengths fitted to the spectrum by nonnegative least squares. Its variance matches the spectrum's within 4%. It is discretized exactly with Van Loan's method at the 0.02 s processing step. A packet that arrives after newer ones is inserted at its measurement time and every later packet is applied again, packets more than 1 s older than the newest are dropped, and the estimate is predicted forward to the present.

Height error against the true motion (RMS 1.13 m), default link:

| Method | Height RMS | Height 99th percentile |
|---|---|---|
| Newest packet as received | 20.8 cm | 56.6 cm |
| Newest packet moved forward by its speed | 21.8 cm | 9.1 cm |
| Filter, packets applied on arrival | 10.8 cm | 28.0 cm |
| Filter, packets applied at their measurement time | 2.3 cm | 3.2 cm |

- At 0.5 s average delay: 4.1 cm for the filter that uses measurement times, 47.7 cm for the one that applies packets on arrival.
- 98.4% of the time the newest packet is under 0.3 s old, and the filter's error is then 8 mm RMS. One second into an outage it is 11.3 cm.
- The filter overstates its own variance: squared error over reported variance averages 0.33. The model's spectrum falls as frequency to the minus fourth power above each oscillator and holds 112 times the deck's energy at 2.5 rad/s. Scaling its process noise by 0.1 brings the ratio to 0.92 but changes the height error by at most 2% and worsens rise speed, so the fitted model stays.
- Forecasting 4 s ahead, the filter's model gives 47% rise speed error against 34% for Part 2's autoregressive model, which therefore keeps making the landing decision.

## Part 2: Predicting the Deck and Choosing When to Land

Every 0.5 s, an autoregressive model of order 30 is fitted by least squares to the last 120 s of noisy measurements (2 Hz) of the landing spot's height and rise speed and the ship's roll and pitch, and run forward 8 s. The aircraft commits only if the predicted rise speed 4 s ahead, at touchdown, leaves a 0.5 m/s margin under the 1.5 m/s closing-speed limit (its own descent is 0.5 m/s) and the predicted deck tilt leaves 2° under 10°.

Over 20 thirty-minute seas, every forecast scored only against motion the fit never saw:

- Landings inside the limits: 85.4% at a random moment, 99.6% when the predictor allows it. A landing is allowed 70% of the time and the average wait is 0.5 s.
- RMS forecast error of rise speed at 4 s: 34% of its RMS with the sliding window, 31% for the same model fitted once on an hour of another sea, 193% for assuming the deck keeps its speed.
- The margin is the smallest swept value that keeps 99.5% of allowed landings inside the limits.

Until Part 4, the descent is a fixed profile that touches down exactly 4 s after committing.

## Part 1: Sea and Ship

**Sea.** 24,000 waves: 1,000 frequency slices of the JONSWAP spectrum (significant wave height 3.25 m, peak period 9.7 s, peak enhancement 3.3), each split into 24 equal-energy direction bands of a cosine-squared spread. Each wave has a random frequency inside its slice, a random direction inside its band, a random phase and a Rayleigh-distributed amplitude, so the surface is a Gaussian random process that never repeats.

**Ship.** A box-shaped hull 130 m long and 15 m wide, pushed toward the average height and slope of the water under it, with a second-order response in heave, roll and pitch. The ship sails at 10 kn with the mean wave direction 30° off the bow, and each wave is felt at its encounter frequency. The landing spot is 50 m aft of and 8 m above the center of gravity.

**Checks against the spectrum,** over 100 thirty-minute records:

| Motion | Predicted RMS | Simulated RMS | Difference |
|---|---|---|---|
| Heave, m | 0.567 | 0.564 | −0.7% ± 0.5% |
| Roll, ° | 3.35 | 3.31 | −1.1% ± 0.8% |
| Pitch, ° | 1.13 | 1.13 | +0.4% ± 0.5% |
| Spot height, m | 1.13 | 1.14 | +0.1% ± 0.5% |
| Spot vertical speed, m/s | 0.937 | 0.939 | +0.3% ± 0.5% |
| Spot side-to-side, m | 0.468 | 0.462 | −1.3% ± 0.8% |

- The averaged wave spectrum is within 12% of the target wherever the target holds at least 5% of its peak, and peaks at 0.653 rad/s against 0.648 rad/s.
- On board, the spectrum peaks at 0.848 rad/s against 0.832 rad/s predicted from the encounter-frequency spectrum (bins 0.012 rad/s wide).
- Record-to-record scatter is 1.05 (wave height) and 1.01 (roll) times that of an ideal Gaussian sea.
- With one direction per slice, the standard deviation of roll's long-run variance between seas was 75%. With 24 it is 8%, against 15% for one thirty-minute record of an ideal sea.
- With evenly spaced frequencies the wave groups would repeat every 28 minutes. Random spacing removes the repeat.

**What the model leaves out:** the hull is a box, there is no yaw, surge or sway, roll damping is linear, and waves are linear in deep water. The radio link's delays, losses and outages are random draws from simple distributions, not a model of a particular radio.

## Running It

Written for MATLAB R2019b or later. It needs no toolboxes.

```matlab
cd tests
runAllTests              % 21 tests, about 210 s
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
