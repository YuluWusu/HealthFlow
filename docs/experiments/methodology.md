# Experimental & Algorithmic Methodology (`ssiic-2026`)

## 1. PPG Heart Rate & HRV (`lib/utils/ppg_analyzer.dart`)

- **Nominal sampling rate:** `30 Hz` (`sampleRate = 30`).
- **Resampling:** Linear interpolation onto a uniform 30 Hz grid (`resample`).
- **Bandpass filtering:** Moving-average baseline subtraction (`window = 23` samples) followed by moving-average smoothing (`window = 5` samples).
- **Warmup & minimum length:** Requires `>= 8 s` (`240` resampled points); discards first `1 s` (`30` samples) for filter stabilization; rejects flat signals (`std < 1e-9`).
- **Period estimation:** Autocorrelation across lags `10..45` (`180..40 BPM`); selects the **smallest local maximum** with `r >= 0.85 * best` to suppress subharmonic halving and dicrotic notch doubling. Rejects signals with peak strength `< 0.3`.
- **Peak detection & refinement:** Threshold `0.2 * std`, minimum spacing `max(8, floor(0.6 * period.lag))`; requires `>= 5` peaks; parabolic sub-sample interpolation clamped to `[-1, 1]` samples.
- **Interval filtering:** Keeps inter-beat intervals in `330..1500 ms`, then keeps intervals within `[0.7 * median, 1.3 * median]` (requires `>= 4` kept intervals).
- **BPM & RMSSD:** `bpm = round(60000 / meanInterval)`. RMSSD is computed strictly over **adjacent kept intervals** (`kept[k+1] == kept[k] + 1`).
- **Quality & reliability thresholds:**
  - `quality = keptFraction * countFactor * periodicityFactor`
  - `isReliable`: `quality >= 0.5`
  - `hrvReliable`: `rmssd != null && periodicity >= 0.75 && quality >= 0.6`
- **Synthetic regression suite (`test/ppg_analyzer_test.dart`):**
  - Pulse model: main Gaussian systolic peak (`ph=0.15, w=0.09`) + secondary dicrotic bump (`0.35`, `ph=0.45, w=0.1`) + drift (`0.3 * ts`) + low-frequency sinusoid (`4 * sin(2π * 0.05 * ts)`) + Gaussian noise + `±6 ms` timestamp jitter.
  - Tested BPM grid: `48, 60, 72, 85, 100, 120, 150` (tolerance `±2 BPM`, `isReliable == true`).
  - High noise test: `75 BPM`, `noise = 1.2` (tolerance `±3 BPM`).
  - HRV direction test: `70 BPM`, `hrvMs = 0` vs `60` (`variable.rmssd > 2 * steady.rmssd`).
  - Rejection tests: pure random noise, constant flat signal (`100`), short signal (`5 s`).

## 2. Pose Estimation & Front Lever TFLite (`lib/features/pose_vision/`)

- **Detector:** Google ML Kit Pose Detection (on-device).
- **Landmark gating:** `minLikelihood = 0.5`; automatically selects left or right body side with higher aggregate confidence.
- **Smoothing:** Exponential Moving Average (`emaAlpha = 0.4`) for displayed angles; `smoothingWindow = 5` sliding ring buffer for TFLite class probabilities.
- **Push-up rep counting hysteresis:** enters down phase below `85.0°` for at least `2` consecutive frames; completes rep above `155.0°`.
- **Front Lever geometric & confidence constants:** `minElbowDeg = 155.0°`, `minBodyLineDeg = 155.0°`, `maxHorizonTiltDeg = 15.0°`, `minGoodConfidence = 0.55`.
- **TFLite model (`assets/models/front_lever_form.tflite`, `14,424` bytes):**
  - Input: `[1, 12]` `float32` (`elbowL`, `elbowR`, `shoulderL`, `shoulderR`, `hipL`, `hipR`, `kneeL`, `kneeR` normalized `[0..1]`; `torso_tilt_sin`, `leg_tilt_sin`, `body_tilt_sin`, `hip_sag_ratio` signed `[-1..1]`).
  - Output: `[1, 5]` probabilities or logits normalized via Softmax.
  - Labels (`0..4`): `correct` (`Chuẩn form`), `legs_too_high` (`Chân cao`), `legs_too_low` (`Chân thấp`), `bent_arms` (`Cong tay`), `hip_sag` (`Không gồng bụng`).
  - Fallback: safe catch on missing native C/JNI runtime (used cleanly in host unit tests); zero-GC reusable buffers.

## 3. SUS Usability Scoring Methodology (Pending Real Survey)

- Standard 10-item System Usability Scale (1 = Strongly Disagree .. 5 = Strongly Agree).
- Participant score: `SUS = 2.5 * (sum(Q_odd - 1) + sum(5 - Q_even))`, range `0..100`.
- Anonymization requirement: assign pseudonymous IDs (`P01`, `P02`, ...); store no names, emails, or personal health measurements.
- Current status on `ssiic-2026`: **no real survey responses exist** — template prepared in `datasets/sus_results.csv`.

## 4. Environment & Verification Execution Summary (`2026-12-19`)

- Host OS: Windows (PowerShell 5.1) with Python 3.12 and Podman (`podman-dev` WSL VM).
- Unavailable CLIs on host: `flutter`, `dart`, `node`, `npm`, `cf`, `wrangler`, `firebase`.
- Flutter container image check: `localhost/ssiic_flutter` was **not present** in `podman-dev` (only `mcr.microsoft.com/mssql/server:2022-latest`). No large container images were downloaded due to host disk budget.
- Therefore:
  - `flutter pub get`, `flutter analyze`, `flutter test`: **NOT executed in this session** (0 passed/failed/skipped reported — do not treat historical commit messages as passing evidence).
  - Python static/schema/asset validations on Task 01–03 branches: **executed and passed** (JSON syntax, brace/paren balance, secret leak scans, Task 02 46-chunk/20-source/32-rule integrity, Task 03 109-exercise export & image path checks, QR placeholder rejection).
