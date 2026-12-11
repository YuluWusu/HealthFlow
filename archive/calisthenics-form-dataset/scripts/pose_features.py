# -*- coding: utf-8 -*-
"""Shared helpers: MediaPipe Pose landmark extraction + the 12 engineered form features.

Feature definitions (must match the mobile app exactly):
  0-7  : joint angles normalised to [0, 1]  (angle_deg / 180)
  8-11 : signed slopes along the image Y axis (Y points DOWN) in [-1, 1]
"""
import os
import shutil
import tempfile

import cv2
import numpy as np

# MediaPipe Pose 33-landmark names (index order)
LANDMARK_NAMES = [
    "nose", "left_eye_inner", "left_eye", "left_eye_outer", "right_eye_inner", "right_eye",
    "right_eye_outer", "left_ear", "right_ear", "mouth_left", "mouth_right",
    "left_shoulder", "right_shoulder", "left_elbow", "right_elbow", "left_wrist", "right_wrist",
    "left_pinky", "right_pinky", "left_index", "right_index", "left_thumb", "right_thumb",
    "left_hip", "right_hip", "left_knee", "right_knee", "left_ankle", "right_ankle",
    "left_heel", "right_heel", "left_foot_index", "right_foot_index",
]
LANDMARK_COLUMNS = [f"{n}_{c}" for n in LANDMARK_NAMES for c in ("x", "y", "z", "visibility")]

FEATURE_NAMES = [
    "elbow_angle_left", "elbow_angle_right",
    "shoulder_angle_left", "shoulder_angle_right",
    "hip_angle_left", "hip_angle_right",
    "knee_angle_left", "knee_angle_right",
    "torso_tilt_sin", "leg_tilt_sin", "body_tilt_sin", "hip_sag_ratio",
]


def calc_angle(a, b, c):
    ba, bc = a - b, c - b
    cos_val = np.dot(ba, bc) / (np.linalg.norm(ba) * np.linalg.norm(bc) + 1e-6)
    return np.degrees(np.arccos(np.clip(cos_val, -1.0, 1.0))) / 180.0


def features_from_xy(xy):
    """xy: (33, 2) array of landmark coordinates in PIXELS (x right, y down)."""
    pt = lambda i: xy[i].astype(np.float32)
    angles8 = [
        calc_angle(pt(11), pt(13), pt(15)),  # elbow L
        calc_angle(pt(12), pt(14), pt(16)),  # elbow R
        calc_angle(pt(13), pt(11), pt(23)),  # shoulder L
        calc_angle(pt(14), pt(12), pt(24)),  # shoulder R
        calc_angle(pt(11), pt(23), pt(27)),  # hip L (shoulder-hip-ankle)
        calc_angle(pt(12), pt(24), pt(28)),  # hip R
        calc_angle(pt(23), pt(25), pt(27)),  # knee L
        calc_angle(pt(24), pt(26), pt(28)),  # knee R
    ]
    sh = (pt(11) + pt(12)) / 2.0
    hip = (pt(23) + pt(24)) / 2.0
    ankle = (pt(27) + pt(28)) / 2.0
    torso_len = np.linalg.norm(hip - sh) + 1e-6
    leg_len = np.linalg.norm(ankle - hip) + 1e-6
    body_len = np.linalg.norm(ankle - sh) + 1e-6
    torso_tilt_sin = (hip[1] - sh[1]) / torso_len          # >0: hip below shoulders
    leg_tilt_sin = (ankle[1] - hip[1]) / leg_len           # >0: legs low | <0: legs high
    body_tilt_sin = (ankle[1] - sh[1]) / body_len          # whole-body slope
    hip_sag_ratio = (hip[1] - (sh[1] + ankle[1]) / 2.0) / body_len  # >0: hip sags
    return np.array(angles8 + [torso_tilt_sin, leg_tilt_sin, body_tilt_sin, hip_sag_ratio],
                    dtype=np.float32)


def open_video(path):
    """OpenCV on Windows cannot open non-ASCII paths -> copy to an ASCII temp file if needed."""
    try:
        path.encode("ascii")
        return cv2.VideoCapture(path), None
    except UnicodeEncodeError:
        tmp = os.path.join(tempfile.gettempdir(), "pose_tmp_video" + os.path.splitext(path)[1])
        shutil.copyfile(path, tmp)
        return cv2.VideoCapture(tmp), tmp


def video_info(path):
    cap, _ = open_video(path)
    info = dict(width=int(cap.get(cv2.CAP_PROP_FRAME_WIDTH)),
                height=int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT)),
                fps=round(float(cap.get(cv2.CAP_PROP_FPS)), 3),
                num_frames=int(cap.get(cv2.CAP_PROP_FRAME_COUNT)))
    info["duration_s"] = round(info["num_frames"] / info["fps"], 3) if info["fps"] else 0.0
    cap.release()
    return info


def extract_video(path, model_complexity=1, min_detection_confidence=0.5):
    """Yields (frame_idx, timestamp_ms, landmarks(33,4) normalised, features(12,)) per detected frame."""
    import mediapipe as mp  # NOTE: mediapipe must be installed in a path WITHOUT non-ASCII chars
    cap, _ = open_video(path)
    w = cap.get(cv2.CAP_PROP_FRAME_WIDTH)
    h = cap.get(cv2.CAP_PROP_FRAME_HEIGHT)
    fps = cap.get(cv2.CAP_PROP_FPS) or 30.0
    with mp.solutions.pose.Pose(static_image_mode=False, model_complexity=model_complexity,
                                min_detection_confidence=min_detection_confidence) as pose:
        idx = 0
        while True:
            ok, frame = cap.read()
            if not ok:
                break
            res = pose.process(cv2.cvtColor(frame, cv2.COLOR_BGR2RGB))
            if res.pose_landmarks:
                lm = np.array([[p.x, p.y, p.z, p.visibility] for p in res.pose_landmarks.landmark],
                              dtype=np.float32)
                xy = lm[:, :2] * np.array([w, h], dtype=np.float32)
                yield idx, round(idx * 1000.0 / fps, 1), lm, features_from_xy(xy)
            idx += 1
    cap.release()
