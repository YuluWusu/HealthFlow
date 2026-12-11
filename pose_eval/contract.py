"""Canonical keypoint contracts, 33<->17 mapping, and 12-feature extraction."""

from __future__ import annotations

from dataclasses import dataclass, field
import math
from typing import Mapping, Optional, Sequence

MEDIAPIPE_33_NAMES: tuple[str, ...] = (
    "nose",
    "left_eye_inner",
    "left_eye",
    "left_eye_outer",
    "right_eye_inner",
    "right_eye",
    "right_eye_outer",
    "left_ear",
    "right_ear",
    "mouth_left",
    "mouth_right",
    "left_shoulder",
    "right_shoulder",
    "left_elbow",
    "right_elbow",
    "left_wrist",
    "right_wrist",
    "left_pinky",
    "right_pinky",
    "left_index",
    "right_index",
    "left_thumb",
    "right_thumb",
    "left_hip",
    "right_hip",
    "left_knee",
    "right_knee",
    "left_ankle",
    "right_ankle",
    "left_heel",
    "right_heel",
    "left_foot_index",
    "right_foot_index",
)

COCO_17_NAMES: tuple[str, ...] = (
    "nose",
    "left_eye",
    "right_eye",
    "left_ear",
    "right_ear",
    "left_shoulder",
    "right_shoulder",
    "left_elbow",
    "right_elbow",
    "left_wrist",
    "right_wrist",
    "left_hip",
    "right_hip",
    "left_knee",
    "right_knee",
    "left_ankle",
    "right_ankle",
)

COCO_TO_MEDIAPIPE_INDEX: dict[int, int] = {
    0: 0,
    1: 2,
    2: 5,
    3: 7,
    4: 8,
    5: 11,
    6: 12,
    7: 13,
    8: 14,
    9: 15,
    10: 16,
    11: 23,
    12: 24,
    13: 25,
    14: 26,
    15: 27,
    16: 28,
}

COMMON_12_KEYPOINTS: tuple[str, ...] = COCO_17_NAMES[5:]

# Official COCO keypoint per-joint sigma values aligned with COCO_17_NAMES.
COCO_SIGMAS: dict[str, float] = {
    "nose": 0.026,
    "left_eye": 0.025,
    "right_eye": 0.025,
    "left_ear": 0.035,
    "right_ear": 0.035,
    "left_shoulder": 0.079,
    "right_shoulder": 0.079,
    "left_elbow": 0.072,
    "right_elbow": 0.072,
    "left_wrist": 0.062,
    "right_wrist": 0.062,
    "left_hip": 0.107,
    "right_hip": 0.107,
    "left_knee": 0.087,
    "right_knee": 0.087,
    "left_ankle": 0.089,
    "right_ankle": 0.089,
}

_SOURCE_NAMES: dict[str, tuple[str, ...]] = {
    "mediapipe_33": MEDIAPIPE_33_NAMES,
    "coco_17": COCO_17_NAMES,
}


@dataclass(frozen=True)
class Keypoint:
    """Single 2D keypoint in normalized image coordinates [0.0, 1.0]."""

    x: float
    y: float
    confidence: float
    visible: bool

    @property
    def in_bounds(self) -> bool:
        return (
            math.isfinite(self.x)
            and math.isfinite(self.y)
            and 0.0 <= self.x <= 1.0
            and 0.0 <= self.y <= 1.0
        )


@dataclass(frozen=True)
class PoseFrame:
    """Intermediate pose frame shared across ground truth and all model outputs."""

    frame_index: int
    timestamp_ms: float
    keypoints: dict[str, Keypoint] = field(default_factory=dict)
    bbox: Optional[tuple[float, float, float, float]] = None
    exercise_id: str = ""
    phase: str = ""
    camera_view: str = ""
    detected: bool = True

    @classmethod
    def from_dict(cls, raw: Mapping[str, object], default_min_conf: float = 0.5) -> "PoseFrame":
        """Build a PoseFrame from serialized intermediate JSON."""
        raw_kps = raw.get("keypoints", {})
        keypoints: dict[str, Keypoint] = {}
        if isinstance(raw_kps, Mapping):
            for name, kp_data in raw_kps.items():
                if not isinstance(kp_data, Mapping):
                    continue
                x = float(kp_data.get("x", 0.0))
                y = float(kp_data.get("y", 0.0))
                conf = float(kp_data.get("confidence", 0.0))
                vis_raw = kp_data.get("visible")
                in_bounds = math.isfinite(x) and math.isfinite(y) and 0.0 <= x <= 1.0 and 0.0 <= y <= 1.0
                visible = bool(vis_raw) if vis_raw is not None else (conf >= default_min_conf and in_bounds)
                keypoints[str(name)] = Keypoint(x=x, y=y, confidence=conf, visible=visible)

        raw_bbox = raw.get("bbox")
        bbox: Optional[tuple[float, float, float, float]] = None
        if isinstance(raw_bbox, Sequence) and len(raw_bbox) == 4:
            bbox = (float(raw_bbox[0]), float(raw_bbox[1]), float(raw_bbox[2]), float(raw_bbox[3]))

        return cls(
            frame_index=int(raw.get("frame_index", 0)),
            timestamp_ms=float(raw.get("timestamp_ms", 0.0)),
            keypoints=keypoints,
            bbox=bbox,
            exercise_id=str(raw.get("exercise_id", "")),
            phase=str(raw.get("phase", "")),
            camera_view=str(raw.get("camera_view", "")),
            detected=bool(raw.get("detected", bool(keypoints))),
        )


def _clamp(value: float, low: float, high: float) -> float:
    return max(low, min(high, value))


def normalize_keypoints(
    raw_points: Sequence[Sequence[float]] | Mapping[str, Sequence[float]],
    source_format: str,
    *,
    image_width: float = 1.0,
    image_height: float = 1.0,
    coords_are_normalized: bool = True,
    min_confidence: float = 0.5,
    canonical_only: bool = True,
) -> dict[str, Keypoint]:
    """Normalize MediaPipe-33 or COCO-17 outputs into canonical Keypoint dicts."""
    if source_format not in _SOURCE_NAMES:
        raise ValueError(f"Unsupported source_format: {source_format!r}")
    if not coords_are_normalized and (image_width <= 0.0 or image_height <= 0.0):
        raise ValueError("image_width and image_height must be positive when normalizing pixels")

    names = _SOURCE_NAMES[source_format]
    allowed = set(COCO_17_NAMES) if canonical_only else set(names)
    scale_x = 1.0 if coords_are_normalized else float(image_width)
    scale_y = 1.0 if coords_are_normalized else float(image_height)

    pairs: list[tuple[str, Sequence[float]]] = []
    if isinstance(raw_points, Mapping):
        for name, values in raw_points.items():
            if name in allowed:
                pairs.append((name, values))
    else:
        if len(raw_points) != len(names):
            raise ValueError(
                f"Expected {len(names)} keypoints for {source_format}, got {len(raw_points)}"
            )
        for name, values in zip(names, raw_points):
            if name in allowed:
                pairs.append((name, values))

    result: dict[str, Keypoint] = {}
    for name, values in pairs:
        if len(values) < 2:
            raise ValueError(f"Keypoint {name!r} must have at least (x, y)")
        x = float(values[0]) / scale_x
        y = float(values[1]) / scale_y
        conf = float(values[2]) if len(values) >= 3 else 1.0
        in_bounds = math.isfinite(x) and math.isfinite(y) and 0.0 <= x <= 1.0 and 0.0 <= y <= 1.0
        visible = math.isfinite(conf) and conf >= min_confidence and in_bounds
        result[name] = Keypoint(x=x, y=y, confidence=conf, visible=visible)
    return result


def calc_normalized_angle(
    a: tuple[float, float],
    b: tuple[float, float],
    c: tuple[float, float],
) -> float:
    """Compute joint angle at vertex b normalized to [0.0, 1.0] (scale-invariant)."""
    ba_x, ba_y = a[0] - b[0], a[1] - b[1]
    bc_x, bc_y = c[0] - b[0], c[1] - b[1]
    norm_ba = math.hypot(ba_x, ba_y)
    norm_bc = math.hypot(bc_x, bc_y)
    if norm_ba < 1e-9 or norm_bc < 1e-9:
        return 0.0
    cos_val = _clamp((ba_x * bc_x + ba_y * bc_y) / (norm_ba * norm_bc), -1.0, 1.0)
    return _clamp(math.acos(cos_val) / math.pi, 0.0, 1.0)


def extract_features_12(
    keypoints: Mapping[str, Keypoint],
    *,
    min_confidence: float = 0.5,
) -> tuple[float, ...]:
    """Port 1-1 of PoseAnalyzer.extractFeatures12 for front_lever_form.tflite ([1, 12])."""

    def point_if_valid(name: str, require_confident: bool) -> Optional[tuple[float, float]]:
        kp = keypoints.get(name)
        if kp is None or not (math.isfinite(kp.x) and math.isfinite(kp.y)):
            return None
        if require_confident and kp.confidence < min_confidence:
            return None
        return (kp.x, kp.y)

    def angle_for(a: str, b: str, c: str, *, require_confident: bool) -> Optional[float]:
        pa = point_if_valid(a, require_confident)
        pb = point_if_valid(b, require_confident)
        pc = point_if_valid(c, require_confident)
        if pa is None or pb is None or pc is None:
            return None
        return calc_normalized_angle(pa, pb, pc)

    def resolve_pair(
        la: str, lb: str, lc: str, ra: str, rb: str, rc: str
    ) -> tuple[float, float]:
        left_conf = angle_for(la, lb, lc, require_confident=True)
        right_conf = angle_for(ra, rb, rc, require_confident=True)
        if left_conf is not None and right_conf is not None:
            return (left_conf, right_conf)
        if left_conf is not None:
            return (left_conf, left_conf)
        if right_conf is not None:
            return (right_conf, right_conf)
        left_raw = angle_for(la, lb, lc, require_confident=False) or 0.0
        right_raw = angle_for(ra, rb, rc, require_confident=False) or 0.0
        return (left_raw, right_raw)

    def midpoint_for(left_name: str, right_name: str) -> Optional[tuple[float, float]]:
        l_conf = point_if_valid(left_name, True)
        r_conf = point_if_valid(right_name, True)
        if l_conf is not None and r_conf is not None:
            return ((l_conf[0] + r_conf[0]) / 2.0, (l_conf[1] + r_conf[1]) / 2.0)
        if l_conf is not None:
            return l_conf
        if r_conf is not None:
            return r_conf
        l_raw = point_if_valid(left_name, False)
        r_raw = point_if_valid(right_name, False)
        if l_raw is not None and r_raw is not None:
            return ((l_raw[0] + r_raw[0]) / 2.0, (l_raw[1] + r_raw[1]) / 2.0)
        return l_raw if l_raw is not None else r_raw

    elbow_l, elbow_r = resolve_pair(
        "left_shoulder", "left_elbow", "left_wrist",
        "right_shoulder", "right_elbow", "right_wrist",
    )
    shoulder_l, shoulder_r = resolve_pair(
        "left_elbow", "left_shoulder", "left_hip",
        "right_elbow", "right_shoulder", "right_hip",
    )
    hip_l, hip_r = resolve_pair(
        "left_shoulder", "left_hip", "left_ankle",
        "right_shoulder", "right_hip", "right_ankle",
    )
    knee_l, knee_r = resolve_pair(
        "left_hip", "left_knee", "left_ankle",
        "right_hip", "right_knee", "right_ankle",
    )

    sh = midpoint_for("left_shoulder", "right_shoulder")
    hip = midpoint_for("left_hip", "right_hip")
    ankle = midpoint_for("left_ankle", "right_ankle")

    torso_tilt_sin = 0.0
    leg_tilt_sin = 0.0
    body_tilt_sin = 0.0
    hip_sag_ratio = 0.0

    if sh is not None and hip is not None and ankle is not None:
        torso_len = math.hypot(hip[0] - sh[0], hip[1] - sh[1]) + 1e-6
        leg_len = math.hypot(ankle[0] - hip[0], ankle[1] - hip[1]) + 1e-6
        body_len = math.hypot(ankle[0] - sh[0], ankle[1] - sh[1]) + 1e-6

        torso_tilt_sin = _clamp((hip[1] - sh[1]) / torso_len, -1.0, 1.0)
        leg_tilt_sin = _clamp((ankle[1] - hip[1]) / leg_len, -1.0, 1.0)
        body_tilt_sin = _clamp((ankle[1] - sh[1]) / body_len, -1.0, 1.0)
        hip_sag_ratio = _clamp((hip[1] - (sh[1] + ankle[1]) / 2.0) / body_len, -1.0, 1.0)

    return (
        elbow_l,
        elbow_r,
        shoulder_l,
        shoulder_r,
        hip_l,
        hip_r,
        knee_l,
        knee_r,
        torso_tilt_sin,
        leg_tilt_sin,
        body_tilt_sin,
        hip_sag_ratio,
    )
