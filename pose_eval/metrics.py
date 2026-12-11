"""Accuracy, temporal stability, and latency/FPS evaluation metrics."""

from __future__ import annotations

from dataclasses import dataclass
import math
import statistics
from typing import Iterable, Mapping, Optional, Sequence

from .contract import COCO_SIGMAS, COMMON_12_KEYPOINTS, Keypoint, PoseFrame


@dataclass(frozen=True)
class JitterSummary:
    """Temporal stability summary across consecutive video frames."""

    mean_jitter: float
    flicker_rate: float
    transition_count: int


@dataclass(frozen=True)
class LatencySummary:
    """Latency and throughput summary after discarding warm-up iterations."""

    sample_count: int
    mean_ms: float
    median_ms: float
    p95_ms: float
    min_ms: float
    max_ms: float
    fps: float


@dataclass(frozen=True)
class ModelEvalSummary:
    """Aggregated evaluation results for one pose model on a shared test set."""

    model_name: str
    frame_count: int
    pose_detection_rate: float
    keypoint_recall: float
    mean_oks: float
    pck_by_threshold: dict[float, float]
    per_keypoint_pck10: dict[str, float]
    per_exercise_oks: dict[str, float]
    jitter: Optional[JitterSummary] = None
    latency: Optional[LatencySummary] = None


def compute_person_scale(frame: PoseFrame) -> Optional[float]:
    """Compute normalization scale sqrt(w * h) from bbox, or fallback to torso length."""
    if frame.bbox is not None:
        w = max(0.0, frame.bbox[2] - frame.bbox[0])
        h = max(0.0, frame.bbox[3] - frame.bbox[1])
        area = w * h
        if area > 1e-12:
            return math.sqrt(area)

    sh_l = frame.keypoints.get("left_shoulder")
    sh_r = frame.keypoints.get("right_shoulder")
    hip_l = frame.keypoints.get("left_hip")
    hip_r = frame.keypoints.get("right_hip")
    torso_lengths: list[float] = []
    for sh, hip in ((sh_l, hip_l), (sh_r, hip_r)):
        if sh is not None and hip is not None and sh.visible and hip.visible:
            dist = math.hypot(hip.x - sh.x, hip.y - sh.y)
            if dist > 1e-9:
                torso_lengths.append(dist)
    if torso_lengths:
        return sum(torso_lengths) / len(torso_lengths)
    return None


def _is_valid_prediction(kp: Optional[Keypoint], min_confidence: float) -> bool:
    return kp is not None and kp.visible and kp.confidence >= min_confidence and kp.in_bounds


def compute_oks(
    gt: PoseFrame,
    pred: PoseFrame,
    *,
    keypoint_names: Sequence[str] = COMMON_12_KEYPOINTS,
    min_confidence: float = 0.5,
) -> Optional[float]:
    """Compute COCO Object Keypoint Similarity on the requested keypoint subset."""
    scale = compute_person_scale(gt)
    if scale is None or scale <= 1e-9:
        return None
    area = scale * scale

    oks_sum = 0.0
    gt_count = 0
    for name in keypoint_names:
        gt_kp = gt.keypoints.get(name)
        if gt_kp is None or not gt_kp.visible:
            continue
        gt_count += 1
        pred_kp = pred.keypoints.get(name)
        if not pred.detected or not _is_valid_prediction(pred_kp, min_confidence):
            continue
        sigma = COCO_SIGMAS.get(name, 0.079)
        dist_sq = (pred_kp.x - gt_kp.x) ** 2 + (pred_kp.y - gt_kp.y) ** 2
        oks_sum += math.exp(-dist_sq / (2.0 * area * (2.0 * sigma) ** 2))

    if gt_count == 0:
        return None
    return oks_sum / gt_count


def compute_sequence_jitter(
    frames: Sequence[PoseFrame],
    *,
    keypoint_names: Sequence[str] = COMMON_12_KEYPOINTS,
    min_confidence: float = 0.5,
) -> JitterSummary:
    """Measure frame-to-frame normalized landmark displacement and visibility flicker."""
    if len(frames) < 2:
        return JitterSummary(mean_jitter=0.0, flicker_rate=0.0, transition_count=0)

    ordered = sorted(frames, key=lambda f: f.frame_index)
    displacements: list[float] = []
    flickers = 0
    transitions = 0

    for prev, curr in zip(ordered, ordered[1:]):
        scale = compute_person_scale(curr) or compute_person_scale(prev) or 1.0
        for name in keypoint_names:
            p_kp = prev.keypoints.get(name) if prev.detected else None
            c_kp = curr.keypoints.get(name) if curr.detected else None
            p_ok = _is_valid_prediction(p_kp, min_confidence)
            c_ok = _is_valid_prediction(c_kp, min_confidence)
            transitions += 1
            if p_ok != c_ok:
                flickers += 1
            elif p_ok and c_ok and p_kp is not None and c_kp is not None:
                displacements.append(math.hypot(c_kp.x - p_kp.x, c_kp.y - p_kp.y) / scale)

    mean_jitter = sum(displacements) / len(displacements) if displacements else 0.0
    flicker_rate = flickers / transitions if transitions else 0.0
    return JitterSummary(
        mean_jitter=mean_jitter,
        flicker_rate=flicker_rate,
        transition_count=transitions,
    )


def summarize_latency_ms(
    samples_ms: Sequence[float],
    *,
    warmup_count: int = 10,
) -> LatencySummary:
    """Summarize inference latency (ms) and throughput (FPS) after warm-up trim."""
    if warmup_count < 0:
        raise ValueError("warmup_count must be >= 0")
    effective = [float(x) for x in samples_ms[warmup_count:] if math.isfinite(x) and x > 0.0]
    if not effective:
        raise ValueError("No valid latency samples remain after warm-up")

    ordered = sorted(effective)
    n = len(ordered)
    p95_idx = min(n - 1, max(0, math.ceil(0.95 * n) - 1))
    mean_ms = statistics.fmean(ordered)
    return LatencySummary(
        sample_count=n,
        mean_ms=mean_ms,
        median_ms=statistics.median(ordered),
        p95_ms=ordered[p95_idx],
        min_ms=ordered[0],
        max_ms=ordered[-1],
        fps=1000.0 / mean_ms,
    )


def evaluate_model_run(
    model_name: str,
    gt_frames: Sequence[PoseFrame],
    pred_frames: Sequence[PoseFrame],
    *,
    keypoint_names: Sequence[str] = COMMON_12_KEYPOINTS,
    pck_thresholds: Sequence[float] = (0.05, 0.10, 0.20),
    min_confidence: float = 0.5,
    latency_samples_ms: Optional[Sequence[float]] = None,
    warmup_count: int = 10,
) -> ModelEvalSummary:
    """Evaluate predictions against ground truth on a shared keypoint subset."""
    pred_by_idx: dict[int, PoseFrame] = {p.frame_index: p for p in pred_frames}

    detected_frames = 0
    gt_visible_total = 0
    pred_recalled_total = 0
    oks_scores: list[float] = []
    pck_hits: dict[float, int] = {t: 0 for t in pck_thresholds}
    pck_total_with_scale = 0
    per_kp_hits: dict[str, int] = {k: 0 for k in keypoint_names}
    per_kp_totals: dict[str, int] = {k: 0 for k in keypoint_names}
    exercise_oks_buckets: dict[str, list[float]] = {}

    for gt in gt_frames:
        pred = pred_by_idx.get(
            gt.frame_index,
            PoseFrame(frame_index=gt.frame_index, timestamp_ms=gt.timestamp_ms, detected=False),
        )
        if pred.detected:
            detected_frames += 1

        oks = compute_oks(gt, pred, keypoint_names=keypoint_names, min_confidence=min_confidence)
        if oks is not None:
            oks_scores.append(oks)
            ex_key = gt.exercise_id or "unspecified"
            exercise_oks_buckets.setdefault(ex_key, []).append(oks)

        scale = compute_person_scale(gt)
        for name in keypoint_names:
            gt_kp = gt.keypoints.get(name)
            if gt_kp is None or not gt_kp.visible:
                continue
            gt_visible_total += 1
            pred_kp = pred.keypoints.get(name) if pred.detected else None
            pred_ok = _is_valid_prediction(pred_kp, min_confidence)
            if pred_ok:
                pred_recalled_total += 1

            if scale is None or scale <= 1e-9:
                continue
            pck_total_with_scale += 1
            per_kp_totals[name] += 1

            if not pred_ok or pred_kp is None:
                continue
            norm_dist = math.hypot(pred_kp.x - gt_kp.x, pred_kp.y - gt_kp.y) / scale
            for thr in pck_thresholds:
                if norm_dist <= thr:
                    pck_hits[thr] += 1
            if norm_dist <= 0.10:
                per_kp_hits[name] += 1

    frame_count = len(gt_frames)
    pck_by_threshold = {
        thr: (pck_hits[thr] / pck_total_with_scale if pck_total_with_scale else 0.0)
        for thr in pck_thresholds
    }
    per_keypoint_pck10 = {
        name: (per_kp_hits[name] / per_kp_totals[name] if per_kp_totals[name] else 0.0)
        for name in keypoint_names
    }
    per_exercise_oks = {
        ex: statistics.fmean(vals) for ex, vals in sorted(exercise_oks_buckets.items())
    }

    jitter = compute_sequence_jitter(
        pred_frames, keypoint_names=keypoint_names, min_confidence=min_confidence
    )
    latency = (
        summarize_latency_ms(latency_samples_ms, warmup_count=warmup_count)
        if latency_samples_ms is not None
        else None
    )

    return ModelEvalSummary(
        model_name=model_name,
        frame_count=frame_count,
        pose_detection_rate=(detected_frames / frame_count if frame_count else 0.0),
        keypoint_recall=(pred_recalled_total / gt_visible_total if gt_visible_total else 0.0),
        mean_oks=(statistics.fmean(oks_scores) if oks_scores else 0.0),
        pck_by_threshold=pck_by_threshold,
        per_keypoint_pck10=per_keypoint_pck10,
        per_exercise_oks=per_exercise_oks,
        jitter=jitter,
        latency=latency,
    )
