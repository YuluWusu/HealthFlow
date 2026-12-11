# Calisthenics Front Lever Form Errors

Short labeled video clips of the **front lever** (a calisthenics static hold), each showing
either **correct form** or **one specific form error**. The dataset also includes per-frame
**MediaPipe Pose landmarks** and **12 engineered biomechanical features**, plus a baseline
TFLite classifier that runs on mobile devices.

Use it for real-time form-feedback apps, pose-based action/quality classification, or as a
small benchmark for video-level generalisation.

## Contents

| | |
|---|---|
| Skill | Front lever |
| Camera views | `front` (v1). Planned: `left`, `right`, `top`, `bottom` |
| Classes | 5 (1 correct + 4 errors) |
| Videos | 15 (3 per class), 1920×1080, 30 fps, ~3–4 s each |
| Frames with pose | 1,602 (pose detected in 100% of frames) |

### Classes

| label_id | label | Vietnamese (original) | Description |
|---|---|---|---|
| 0 | `correct` | Chuẩn form | Arms locked, body straight and horizontal |
| 1 | `legs_too_high` | Chân cao | Legs raised above the horizontal line |
| 2 | `legs_too_low` | Chân thấp | Legs/body dropped below the horizontal line |
| 3 | `bent_arms` | Cong tay | Elbows bent instead of locked straight |
| 4 | `hip_sag` | Không gồng bụng | Core not engaged, hips break the straight body line |

## Folder structure

```
calisthenics-form-dataset/
├── README.md
├── dataset-metadata.json        # Kaggle API metadata
├── labels.csv                   # label_id, label, label_vi, description
├── metadata.csv                 # one row per video
├── videos/
│   └── front_lever/<view>/<label>/front_lever_<view>_<label>_<NNN>.mp4
├── pose/
│   ├── pose_landmarks.csv       # 33 MediaPipe landmarks per frame
│   └── pose_features.csv        # 12 engineered features per frame
├── baseline/
│   ├── front_lever_form.tflite  # 12 features -> 5 class probabilities
│   ├── labels.txt
│   ├── model_info.json
│   └── eval_report.txt
└── scripts/
    ├── pose_features.py         # feature definitions (shared)
    ├── extract_pose.py          # videos -> pose/*.csv
    ├── train_baseline.py        # pose_features.csv -> baseline/
    └── requirements.txt
```

## File descriptions

### `metadata.csv` (one row per video)
| column | description |
|---|---|
| `video_id` | unique id, equals the file name without extension |
| `file_path` | path relative to the dataset root |
| `skill`, `view` | e.g. `front_lever`, `front` |
| `label_id`, `label`, `label_vi` | class (see table above) |
| `subject_id` | athlete id (blank if not annotated) |
| `fold` | 0/1/2, recommended cross-validation fold (one video per class per fold) |
| `original_path` | original file name in the raw Vietnamese folder layout |
| `width`, `height`, `fps`, `num_frames`, `duration_s` | video properties |

### `pose/pose_landmarks.csv` (one row per frame with a detected pose)
`video_id, frame_idx, timestamp_ms, label_id, label, fold` then, for each of the 33
[MediaPipe Pose landmarks](https://ai.google.dev/edge/mediapipe/solutions/vision/pose_landmarker)
(`nose`, `left_shoulder`, …, `right_foot_index`): `<name>_x, <name>_y, <name>_z, <name>_visibility`.
`x`, `y` are normalised to [0, 1] by image width/height (y points **down**). `z` is relative depth
with the hips as the origin.
Extracted with MediaPipe 0.10.21 `solutions.pose`, `model_complexity=1`, video (tracking) mode.

### `pose/pose_features.csv` (one row per frame)
Same key columns, then 12 features computed in **pixel** coordinates:

| # | feature | range | meaning |
|---|---|---|---|
| 0–1 | `elbow_angle_left/right` | 0–1 | shoulder-elbow-wrist angle / 180° (catches `bent_arms`) |
| 2–3 | `shoulder_angle_left/right` | 0–1 | elbow-shoulder-hip angle / 180° |
| 4–5 | `hip_angle_left/right` | 0–1 | shoulder-hip-ankle angle / 180° |
| 6–7 | `knee_angle_left/right` | 0–1 | hip-knee-ankle angle / 180° |
| 8 | `torso_tilt_sin` | −1…1 | (hip.y − shoulder.y) / torso length. >0 means hips below shoulders |
| 9 | `leg_tilt_sin` | −1…1 | (ankle.y − hip.y) / leg length. >0 legs low, <0 legs high |
| 10 | `body_tilt_sin` | −1…1 | (ankle.y − shoulder.y) / body length |
| 11 | `hip_sag_ratio` | ≈−0.5…0.5 | hip offset from the shoulder-ankle midpoint / body length (catches `hip_sag`) |

Shoulder/hip/ankle points are the midpoints of the left and right landmarks. The signed
features (8–11) tell "above" apart from "below" the horizontal, which unsigned 0–180° angles
cannot do. They are also unchanged by a horizontal (left/right) flip.

## Recommended evaluation

Frames within a clip are almost identical. **Never split train/test by frame**: that leaks
data and gives ~99% fake accuracy. Split **by video** instead, e.g. leave-one-fold-out over the
`fold` column, or `GroupKFold` with `groups=video_id`.

## Baseline

MLP 12 → 64 → 32 → 5 (BatchNorm + Dropout), trained on `pose_features.csv`, 3-fold
leave-one-video-per-class-out CV:

| metric | value |
|---|---|
| frame accuracy | 0.81 (macro F1 0.81) |
| video accuracy (majority vote over frames) | 12 / 15 |

Main confusions: `legs_too_high` vs `hip_sag`, and `correct` vs `legs_too_low`.
Full report: `baseline/eval_report.txt`.

The exported `front_lever_form.tflite` (~14 KB) takes a `float32[1,12]` feature vector and
returns `float32[1,5]` softmax probabilities in `label_id` order. On device: run MediaPipe Pose,
compute the 12 features with the formulas above, then average the predictions over the last
15–30 frames before showing feedback.

## Reproduce

```bash
pip install -r scripts/requirements.txt
python scripts/extract_pose.py      # regenerate pose/*.csv from videos
python scripts/train_baseline.py    # regenerate baseline/
```
> On Windows, install Python packages in a path **without non-ASCII characters**, because
> MediaPipe fails to load its graph files from such paths.

## Limitations

- Small: 15 clips and only a few athletes. The baseline varies a lot between folds.
- Only the frontal view is available so far.
- Each clip shows one deliberately performed error. Real attempts can mix several errors.

## Collection & consent

Recorded by the dataset authors for the SSIIC 2026 project.
<!-- TODO: confirm that every person shown consented to publication, then keep/edit this line -->
All people shown agreed to be recorded and to have the recordings published.

## License

CC BY-NC-SA 4.0. Please cite this dataset if you use it.
