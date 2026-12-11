"""Colab/offline inference adapters for MediaPipe Pose Landmarker and Ultralytics YOLO Pose."""

from __future__ import annotations

from dataclasses import dataclass, field
import json
from pathlib import Path
import time
from typing import Any, Callable, Iterable, Mapping, Optional, Protocol, Sequence

from .contract import (
    COCO_17_NAMES,
    Keypoint,
    PoseFrame,
    extract_features_12,
    normalize_keypoints,
)
from .metrics import LatencySummary, compute_sequence_jitter, summarize_latency_ms


class PoseDetectorAdapter(Protocol):
    """Unified single-frame pose detector interface for MediaPipe and YOLO models."""

    model_name: str

    def predict_frame(
        self,
        frame_rgb: Any,
        *,
        frame_index: int,
        timestamp_ms: float,
        image_width: int,
        image_height: int,
    ) -> PoseFrame:
        """Run inference on an RGB frame and return a normalized PoseFrame."""


@dataclass(frozen=True)
class InferenceRunResult:
    """Outputs produced by running one detector over a sequence of frames."""

    model_name: str
    frames: list[PoseFrame]
    latency_ms: list[float]
    features12_series: list[tuple[float, ...]]
    detection_rate: float
    mean_jitter: float
    flicker_rate: float
    latency_summary: Optional[LatencySummary]
    metadata: dict[str, str] = field(default_factory=dict)


def frames_to_json_payload(frames: Sequence[PoseFrame]) -> dict[str, object]:
    """Serialize PoseFrame objects into the shared intermediate JSON schema."""
    serialized: list[dict[str, object]] = []
    for f in frames:
        serialized.append(
            {
                "frame_index": f.frame_index,
                "timestamp_ms": round(f.timestamp_ms, 3),
                "exercise_id": f.exercise_id,
                "phase": f.phase,
                "camera_view": f.camera_view,
                "detected": f.detected,
                "bbox": list(f.bbox) if f.bbox is not None else None,
                "keypoints": {
                    name: {
                        "x": round(kp.x, 6),
                        "y": round(kp.y, 6),
                        "confidence": round(kp.confidence, 4),
                        "visible": kp.visible,
                    }
                    for name, kp in f.keypoints.items()
                },
            }
        )
    return {"schema_version": "1.0.0", "frames": serialized}


def _box_iou(
    a: tuple[float, float, float, float],
    b: tuple[float, float, float, float],
) -> float:
    ix1 = max(a[0], b[0])
    iy1 = max(a[1], b[1])
    ix2 = min(a[2], b[2])
    iy2 = min(a[3], b[3])
    iw = max(0.0, ix2 - ix1)
    ih = max(0.0, iy2 - iy1)
    inter = iw * ih
    if inter <= 0.0:
        return 0.0
    area_a = max(0.0, a[2] - a[0]) * max(0.0, a[3] - a[1])
    area_b = max(0.0, b[2] - b[0]) * max(0.0, b[3] - b[1])
    union = area_a + area_b - inter
    return inter / union if union > 1e-9 else 0.0


def _bbox_from_visible_keypoints(
    keypoints: Mapping[str, Keypoint],
) -> Optional[tuple[float, float, float, float]]:
    xs = [kp.x for kp in keypoints.values() if kp.visible and kp.in_bounds]
    ys = [kp.y for kp in keypoints.values() if kp.visible and kp.in_bounds]
    if len(xs) < 2:
        return None
    return (min(xs), min(ys), max(xs), max(ys))


def _bbox_from_raw_points(
    points: Sequence[Sequence[float]],
    min_confidence: float,
) -> Optional[tuple[float, float, float, float]]:
    xs = [float(p[0]) for p in points if len(p) >= 3 and float(p[2]) >= min_confidence]
    ys = [float(p[1]) for p in points if len(p) >= 3 and float(p[2]) >= min_confidence]
    if len(xs) < 2:
        xs = [float(p[0]) for p in points if len(p) >= 2]
        ys = [float(p[1]) for p in points if len(p) >= 2]
    if len(xs) < 2:
        return None
    return (min(xs), min(ys), max(xs), max(ys))


def _select_subject_person(
    keypoints_list: Sequence[Sequence[Sequence[float]]],
    boxes_xyxy: Optional[Sequence[Sequence[float]]] = None,
    box_confs: Optional[Sequence[float]] = None,
    prev_bbox: Optional[tuple[float, float, float, float]] = None,
    *,
    min_confidence: float = 0.5,
    min_track_iou: float = 0.2,
) -> tuple[Optional[Sequence[Sequence[float]]], Optional[tuple[float, float, float, float]]]:
    """Select the primary foreground subject and maintain continuity via IoU tracking."""
    if not keypoints_list:
        return None, None

    candidates: list[tuple[int, Optional[tuple[float, float, float, float]], float]] = []
    for idx, pts in enumerate(keypoints_list):
        bbox: Optional[tuple[float, float, float, float]] = None
        if boxes_xyxy is not None and idx < len(boxes_xyxy) and len(boxes_xyxy[idx]) == 4:
            b = boxes_xyxy[idx]
            bbox = (float(b[0]), float(b[1]), float(b[2]), float(b[3]))
        else:
            bbox = _bbox_from_raw_points(pts, min_confidence)
        conf = float(box_confs[idx]) if box_confs is not None and idx < len(box_confs) else 1.0
        candidates.append((idx, bbox, conf))

    if prev_bbox is not None:
        iou_scored = [
            (_box_iou(prev_bbox, bbox), conf, idx, bbox)
            for idx, bbox, conf in candidates
            if bbox is not None
        ]
        if iou_scored:
            best_iou, _, best_idx, best_bbox = max(iou_scored, key=lambda item: (item[0], item[1]))
            if best_iou >= min_track_iou:
                return keypoints_list[best_idx], best_bbox

    def foreground_score(item: tuple[int, Optional[tuple[float, float, float, float]], float]) -> float:
        _, bbox, conf = item
        if bbox is None:
            return 0.0
        area = max(0.0, bbox[2] - bbox[0]) * max(0.0, bbox[3] - bbox[1])
        return area * (0.5 + 0.5 * max(0.0, min(1.0, conf)))

    best_idx, best_bbox, _ = max(candidates, key=foreground_score)
    return keypoints_list[best_idx], best_bbox


class MediaPipeLandmarkerAdapter:
    """Adapter around mediapipe.tasks.vision.PoseLandmarker (33 landmarks)."""

    def __init__(
        self,
        model_asset_path: str | Path,
        *,
        model_name: str = "mediapipe",
        running_mode: str = "video",
        min_confidence: float = 0.5,
        landmarker_override: Any = None,
    ) -> None:
        if running_mode not in ("video", "image"):
            raise ValueError(f"Unsupported running_mode: {running_mode!r}")
        self.model_name = model_name
        self.running_mode = running_mode
        self.min_confidence = min_confidence
        self._landmarker = landmarker_override
        self._model_asset_path = str(model_asset_path)
        self._last_video_ts_ms = -1

    @property
    def metadata(self) -> dict[str, str]:
        return {
            "running_mode": self.running_mode,
            "model_asset": Path(self._model_asset_path).name,
        }

    def reset(self) -> None:
        self._last_video_ts_ms = -1

    def _ensure_landmarker(self) -> Any:
        if self._landmarker is not None:
            return self._landmarker
        import mediapipe as mp
        from mediapipe.tasks import python as mp_python
        from mediapipe.tasks.python import vision

        mode = (
            vision.RunningMode.VIDEO
            if self.running_mode == "video"
            else vision.RunningMode.IMAGE
        )
        options = vision.PoseLandmarkerOptions(
            base_options=mp_python.BaseOptions(model_asset_path=self._model_asset_path),
            running_mode=mode,
            num_poses=1,
            min_pose_detection_confidence=self.min_confidence,
            min_pose_presence_confidence=self.min_confidence,
        )
        self._landmarker = vision.PoseLandmarker.create_from_options(options)
        self._mp = mp
        return self._landmarker

    def predict_frame(
        self,
        frame_rgb: Any,
        *,
        frame_index: int,
        timestamp_ms: float,
        image_width: int,
        image_height: int,
    ) -> PoseFrame:
        landmarker = self._ensure_landmarker()
        payload = (
            self._mp.Image(image_format=self._mp.ImageFormat.SRGB, data=frame_rgb)
            if hasattr(self, "_mp")
            else frame_rgb
        )
        if self.running_mode == "video":
            ts_int = max(self._last_video_ts_ms + 1, int(round(timestamp_ms)))
            self._last_video_ts_ms = ts_int
            result = landmarker.detect_for_video(payload, ts_int)
        else:
            result = landmarker.detect(payload)

        poses = getattr(result, "pose_landmarks", None) or []
        if not poses:
            return PoseFrame(frame_index=frame_index, timestamp_ms=timestamp_ms, detected=False)

        raw_33 = [
            (
                float(lm.x),
                float(lm.y),
                float(getattr(lm, "visibility", getattr(lm, "presence", 1.0))),
            )
            for lm in poses[0]
        ]
        kps = normalize_keypoints(
            raw_33,
            "mediapipe_33",
            coords_are_normalized=True,
            min_confidence=self.min_confidence,
            canonical_only=True,
        )
        bbox = _bbox_from_visible_keypoints(kps)
        return PoseFrame(
            frame_index=frame_index,
            timestamp_ms=timestamp_ms,
            keypoints=kps,
            bbox=bbox,
            detected=True,
        )


class YoloPoseAdapter:
    """Unified adapter for Ultralytics YOLOv8-Pose and YOLO26-Pose (17 COCO keypoints)."""

    def __init__(
        self,
        weights_path: str,
        *,
        model_name: str,
        imgsz: int = 640,
        min_confidence: float = 0.5,
        device: Optional[str] = None,
        min_track_iou: float = 0.2,
        model_override: Any = None,
    ) -> None:
        self.model_name = model_name
        self.weights_path = weights_path
        self.imgsz = imgsz
        self.min_confidence = min_confidence
        self.device = device
        self.min_track_iou = min_track_iou
        self._model = model_override
        self._prev_bbox: Optional[tuple[float, float, float, float]] = None

    @property
    def metadata(self) -> dict[str, str]:
        return {
            "weights": Path(self.weights_path).name,
            "imgsz": str(self.imgsz),
            "device": self.device or "auto",
            "subject_selection": f"iou_track({self.min_track_iou})+foreground_area",
        }

    def reset(self) -> None:
        self._prev_bbox = None

    def _ensure_model(self) -> Any:
        if self._model is None:
            from ultralytics import YOLO

            self._model = YOLO(self.weights_path)
        return self._model

    def predict_frame(
        self,
        frame_rgb: Any,
        *,
        frame_index: int,
        timestamp_ms: float,
        image_width: int,
        image_height: int,
    ) -> PoseFrame:
        model = self._ensure_model()
        kwargs: dict[str, Any] = {"imgsz": self.imgsz, "verbose": False}
        if self.device is not None:
            kwargs["device"] = self.device
        results = model.predict(frame_rgb, **kwargs)
        if not results:
            return PoseFrame(frame_index=frame_index, timestamp_ms=timestamp_ms, detected=False)

        res = results[0]
        kpts_obj = getattr(res, "keypoints", None)
        if kpts_obj is None or getattr(kpts_obj, "xyn", None) is None:
            return PoseFrame(frame_index=frame_index, timestamp_ms=timestamp_ms, detected=False)

        xyn_list = kpts_obj.xyn.tolist()
        conf_list = kpts_obj.conf.tolist() if getattr(kpts_obj, "conf", None) is not None else None
        if not xyn_list:
            return PoseFrame(frame_index=frame_index, timestamp_ms=timestamp_ms, detected=False)

        merged_people: list[list[tuple[float, float, float]]] = []
        for idx, person_xy in enumerate(xyn_list):
            person_conf = conf_list[idx] if conf_list is not None and idx < len(conf_list) else None
            merged_people.append(
                [
                    (
                        float(pt[0]),
                        float(pt[1]),
                        float(person_conf[j]) if person_conf is not None and j < len(person_conf) else 1.0,
                    )
                    for j, pt in enumerate(person_xy)
                ]
            )

        boxes_obj = getattr(res, "boxes", None)
        boxes_xyn = (
            boxes_obj.xyxyn.tolist()
            if boxes_obj is not None and getattr(boxes_obj, "xyxyn", None) is not None
            else None
        )
        box_confs = (
            boxes_obj.conf.tolist()
            if boxes_obj is not None and getattr(boxes_obj, "conf", None) is not None
            else None
        )

        best_kps, bbox = _select_subject_person(
            merged_people,
            boxes_xyn,
            box_confs,
            self._prev_bbox,
            min_confidence=self.min_confidence,
            min_track_iou=self.min_track_iou,
        )
        if best_kps is None or len(best_kps) != len(COCO_17_NAMES):
            return PoseFrame(frame_index=frame_index, timestamp_ms=timestamp_ms, detected=False)

        self._prev_bbox = bbox
        kps = normalize_keypoints(
            best_kps,
            "coco_17",
            coords_are_normalized=True,
            min_confidence=self.min_confidence,
            canonical_only=True,
        )
        return PoseFrame(
            frame_index=frame_index,
            timestamp_ms=timestamp_ms,
            keypoints=kps,
            bbox=bbox or _bbox_from_visible_keypoints(kps),
            detected=True,
        )


def iter_video_frames(
    video_path: str | Path,
    *,
    max_frames: Optional[int] = None,
    stride: int = 1,
) -> Iterable[tuple[int, float, Any, int, int]]:
    """Yield (frame_index, timestamp_ms, frame_rgb, width, height) from a video file."""
    import cv2

    cap = cv2.VideoCapture(str(video_path))
    if not cap.isOpened():
        raise FileNotFoundError(f"Cannot open video: {video_path}")
    try:
        fps = cap.get(cv2.CAP_PROP_FPS) or 30.0
        idx = 0
        yielded = 0
        while True:
            ok, frame_bgr = cap.read()
            if not ok:
                break
            if idx % max(1, stride) == 0:
                frame_rgb = cv2.cvtColor(frame_bgr, cv2.COLOR_BGR2RGB)
                h, w = frame_rgb.shape[:2]
                ts_ms = (idx * 1000.0) / fps
                yield idx, ts_ms, frame_rgb, int(w), int(h)
                yielded += 1
                if max_frames is not None and yielded >= max_frames:
                    break
            idx += 1
    finally:
        cap.release()


def run_pose_inference(
    adapter: PoseDetectorAdapter,
    frames_iter: Iterable[tuple[int, float, Any, int, int]],
    *,
    exercise_id: str = "",
    camera_view: str = "",
    min_confidence: float = 0.5,
    warmup_count: int = 10,
    clock: Callable[[], float] = time.perf_counter,
) -> InferenceRunResult:
    """Run a detector across frames, recording latency, jitter, and features12."""
    reset_fn = getattr(adapter, "reset", None)
    if callable(reset_fn):
        reset_fn()

    pose_frames: list[PoseFrame] = []
    latencies: list[float] = []
    features_series: list[tuple[float, ...]] = []

    for frame_idx, ts_ms, frame_rgb, width, height in frames_iter:
        t0 = clock()
        frame = adapter.predict_frame(
            frame_rgb,
            frame_index=frame_idx,
            timestamp_ms=ts_ms,
            image_width=width,
            image_height=height,
        )
        t1 = clock()
        latencies.append((t1 - t0) * 1000.0)
        enriched = PoseFrame(
            frame_index=frame.frame_index,
            timestamp_ms=frame.timestamp_ms,
            keypoints=frame.keypoints,
            bbox=frame.bbox,
            exercise_id=exercise_id,
            phase=frame.phase,
            camera_view=camera_view,
            detected=frame.detected,
        )
        pose_frames.append(enriched)
        features_series.append(
            extract_features_12(enriched.keypoints, min_confidence=min_confidence)
            if enriched.detected
            else (0.0,) * 12
        )

    detected_count = sum(1 for f in pose_frames if f.detected)
    detection_rate = detected_count / len(pose_frames) if pose_frames else 0.0
    jitter = compute_sequence_jitter(pose_frames, min_confidence=min_confidence)
    lat_summary = (
        summarize_latency_ms(latencies, warmup_count=warmup_count)
        if len(latencies) > warmup_count
        else None
    )
    meta = dict(getattr(adapter, "metadata", {}))

    return InferenceRunResult(
        model_name=adapter.model_name,
        frames=pose_frames,
        latency_ms=latencies,
        features12_series=features_series,
        detection_rate=detection_rate,
        mean_jitter=jitter.mean_jitter,
        flicker_rate=jitter.flicker_rate,
        latency_summary=lat_summary,
        metadata=meta,
    )


def save_inference_artifacts(
    result: InferenceRunResult,
    output_dir: str | Path,
) -> tuple[Path, Path]:
    """Write pred_<model>.json and lat_<model>.json for pose_eval compare."""
    root = Path(output_dir)
    root.mkdir(parents=True, exist_ok=True)
    pred_path = root / f"pred_{result.model_name}.json"
    lat_path = root / f"lat_{result.model_name}.json"
    pred_path.write_text(
        json.dumps(frames_to_json_payload(result.frames), indent=2),
        encoding="utf-8",
    )
    lat_path.write_text(
        json.dumps(
            {
                "model_name": result.model_name,
                "metadata": result.metadata,
                "latency_ms": result.latency_ms,
            }
        ),
        encoding="utf-8",
    )
    return pred_path, lat_path
