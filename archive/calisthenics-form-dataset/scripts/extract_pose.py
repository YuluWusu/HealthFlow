# -*- coding: utf-8 -*-
"""Re-generate pose CSVs from the raw videos listed in metadata.csv.

Usage (from the dataset root):
    python scripts/extract_pose.py
Outputs:
    pose/pose_landmarks.csv  - 33 MediaPipe landmarks (x, y, z, visibility) per frame
    pose/pose_features.csv   - 12 engineered form features per frame
"""
import csv
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pose_features import LANDMARK_COLUMNS, FEATURE_NAMES, extract_video  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KEY_COLS = ["video_id", "frame_idx", "timestamp_ms", "label_id", "label", "fold"]


def main():
    with open(os.path.join(ROOT, "metadata.csv"), encoding="utf-8") as f:
        videos = list(csv.DictReader(f))
    os.makedirs(os.path.join(ROOT, "pose"), exist_ok=True)
    f_lm = open(os.path.join(ROOT, "pose", "pose_landmarks.csv"), "w", newline="", encoding="utf-8")
    f_ft = open(os.path.join(ROOT, "pose", "pose_features.csv"), "w", newline="", encoding="utf-8")
    w_lm, w_ft = csv.writer(f_lm), csv.writer(f_ft)
    w_lm.writerow(KEY_COLS + LANDMARK_COLUMNS)
    w_ft.writerow(KEY_COLS + FEATURE_NAMES)
    for v in videos:
        key = [v["video_id"]]
        n = 0
        for idx, ts, lm, feat in extract_video(os.path.join(ROOT, v["file_path"])):
            k = key + [idx, ts, v["label_id"], v["label"], v["fold"]]
            w_lm.writerow(k + [f"{x:.6f}" for x in lm.reshape(-1)])
            w_ft.writerow(k + [f"{x:.6f}" for x in feat])
            n += 1
        print(f"{v['video_id']}: {n}/{v['num_frames']} frames with pose")
    f_lm.close(); f_ft.close()


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    main()
