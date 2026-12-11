"""HealthFlow Pose Estimation contract, feature extraction, and evaluation toolkit."""

from .contract import (
    COCO_17_NAMES,
    COCO_SIGMAS,
    COCO_TO_MEDIAPIPE_INDEX,
    COMMON_12_KEYPOINTS,
    MEDIAPIPE_33_NAMES,
    Keypoint,
    PoseFrame,
    calc_normalized_angle,
    extract_features_12,
    normalize_keypoints,
)
from .dataset import DatasetValidationReport, validate_manifest_records
from .metrics import (
    JitterSummary,
    LatencySummary,
    ModelEvalSummary,
    compute_oks,
    compute_sequence_jitter,
    evaluate_model_run,
    summarize_latency_ms,
)
from .report import render_comparison_markdown, write_comparison_csv

__all__ = [
    "COCO_17_NAMES",
    "COCO_SIGMAS",
    "COCO_TO_MEDIAPIPE_INDEX",
    "COMMON_12_KEYPOINTS",
    "MEDIAPIPE_33_NAMES",
    "Keypoint",
    "PoseFrame",
    "DatasetValidationReport",
    "JitterSummary",
    "LatencySummary",
    "ModelEvalSummary",
    "calc_normalized_angle",
    "extract_features_12",
    "normalize_keypoints",
    "validate_manifest_records",
    "compute_oks",
    "compute_sequence_jitter",
    "evaluate_model_run",
    "summarize_latency_ms",
    "render_comparison_markdown",
    "write_comparison_csv",
]
