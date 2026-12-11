"""FastAPI server for running Colab Pose Estimation inference from Flutter Web."""

from __future__ import annotations

import base64
from pathlib import Path
import tempfile
from typing import Any, Optional
import urllib.request

from .biomechanics import analyze_pose_sequence
from .contract import PoseFrame
from .runners import MediaPipeLandmarkerAdapter, YoloPoseAdapter, iter_video_frames, run_pose_inference

SUPPORTED_MODELS: tuple[str, ...] = ("mediapipe_lite", "mediapipe_heavy", "yolov8", "yolo26")
_MP_TASK_URLS: dict[str, str] = {
    "mediapipe_lite": "https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_lite/float16/latest/pose_landmarker_lite.task",
    "mediapipe_heavy": "https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_heavy/float16/latest/pose_landmarker_heavy.task",
}
_YOLO_WEIGHTS: dict[str, str] = {
    "yolov8": "yolov8n-pose.pt",
    "yolo26": "yolo26n-pose.pt",
}
_ADAPTER_CACHE: dict[str, Any] = {}


def get_adapter(model_name: str, *, models_dir: str | Path = "/content/models") -> Any:
    """Return a cached MediaPipe or YOLO pose adapter for the requested model name."""
    if model_name not in SUPPORTED_MODELS:
        raise ValueError(f"Unsupported model_name {model_name!r}; expected one of {SUPPORTED_MODELS}")
    if model_name in _ADAPTER_CACHE:
        return _ADAPTER_CACHE[model_name]

    if model_name in _MP_TASK_URLS:
        root = Path(models_dir)
        root.mkdir(parents=True, exist_ok=True)
        task_path = root / f"{model_name.replace('mediapipe_', 'pose_landmarker_')}.task"
        if not task_path.exists():
            urllib.request.urlretrieve(_MP_TASK_URLS[model_name], task_path)
        adapter: Any = MediaPipeLandmarkerAdapter(
            task_path,
            model_name=model_name,
            running_mode="video",
            min_confidence=0.5,
        )
    else:
        adapter = YoloPoseAdapter(
            _YOLO_WEIGHTS[model_name],
            model_name=model_name,
            imgsz=640,
            min_confidence=0.5,
        )
    _ADAPTER_CACHE[model_name] = adapter
    return adapter


def _encode_jpeg_b64(frame_rgb: Any, *, max_width: int = 480, quality: int = 65) -> str:
    import cv2

    h, w = frame_rgb.shape[:2]
    if w > max_width and w > 0:
        new_h = max(1, int(round(h * (max_width / float(w)))))
        resized = cv2.resize(frame_rgb, (max_width, new_h), interpolation=cv2.INTER_AREA)
    else:
        resized = frame_rgb
    bgr = cv2.cvtColor(resized, cv2.COLOR_RGB2BGR)
    ok, buf = cv2.imencode(".jpg", bgr, [int(cv2.IMWRITE_JPEG_QUALITY), quality])
    if not ok:
        raise RuntimeError("Failed to encode JPEG frame")
    return base64.b64encode(buf.tobytes()).decode("ascii")


def process_video_for_web(
    video_path: str | Path,
    *,
    exercise_id: str = "pushups",
    model_name: str = "mediapipe_lite",
    max_frames: int = 180,
    max_playback_frames: int = 45,
    adapter_override: Any = None,
) -> dict[str, Any]:
    """Run pose inference on video and package playback frames + telemetry + set report."""
    adapter = adapter_override or get_adapter(model_name)
    captured_rgb: dict[int, tuple[Any, int, int]] = {}

    def frame_stream():
        for idx, ts_ms, rgb, w, h in iter_video_frames(video_path, max_frames=max_frames):
            captured_rgb[idx] = (rgb, w, h)
            yield idx, ts_ms, rgb, w, h

    run_res = run_pose_inference(
        adapter,
        frame_stream(),
        exercise_id=exercise_id,
        camera_view="side",
        warmup_count=10,
    )
    fps = run_res.latency_summary.fps if run_res.latency_summary else 30.0
    telemetry_list, set_report = analyze_pose_sequence(
        run_res.frames,
        exercise_key=exercise_id,
        model_name=model_name,
        fps_override=fps,
    )

    total = len(run_res.frames)
    step = max(1, math_ceil_div(total, max(1, max_playback_frames)))
    playback_frames: list[dict[str, Any]] = []
    for i in range(0, total, step):
        pf: PoseFrame = run_res.frames[i]
        tel = telemetry_list[i]
        rgb, w, h = captured_rgb[pf.frame_index]
        playback_frames.append(
            {
                "frame_index": pf.frame_index,
                "timestamp_ms": pf.timestamp_ms,
                "width": w,
                "height": h,
                "jpeg_b64": _encode_jpeg_b64(rgb),
                "bbox": list(pf.bbox) if pf.bbox is not None else None,
                "keypoints": {
                    name: {
                        "x": round(kp.x, 5),
                        "y": round(kp.y, 5),
                        "confidence": round(kp.confidence, 3),
                        "visible": kp.visible,
                    }
                    for name, kp in pf.keypoints.items()
                },
                "telemetry": tel,
            }
        )

    return {
        "schema_version": "1.0.0",
        "model_name": model_name,
        "exercise_id": exercise_id,
        "video_meta": {
            "frames_processed": total,
            "playback_frames": len(playback_frames),
            "fps": round(fps, 1),
            "detection_rate": round(run_res.detection_rate, 4),
            "mean_jitter": round(run_res.mean_jitter, 4),
        },
        "playback_frames": playback_frames,
        "set_report": set_report,
    }


def math_ceil_div(a: int, b: int) -> int:
    return (a + b - 1) // b


def create_app() -> Any:
    """Create FastAPI app with CORS enabled for Flutter Web requests."""
    from fastapi import FastAPI, File, Form, HTTPException, UploadFile
    from fastapi.middleware.cors import CORSMiddleware

    app = FastAPI(title="HealthFlow Colab Pose API", version="1.0.0")
    app.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_credentials=False,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    @app.get("/health")
    def health() -> dict[str, Any]:
        return {"status": "ok", "models": list(SUPPORTED_MODELS)}

    @app.post("/analyze")
    async def analyze(
        file: UploadFile = File(...),
        exercise_id: str = Form("pushups"),
        model_name: str = Form("mediapipe_lite"),
        max_frames: int = Form(180),
        max_playback_frames: int = Form(45),
    ) -> dict[str, Any]:
        if model_name not in SUPPORTED_MODELS:
            raise HTTPException(status_code=400, detail=f"Unsupported model: {model_name}")
        suffix = Path(file.filename or "upload.webm").suffix or ".webm"
        data = await file.read()
        if not data:
            raise HTTPException(status_code=400, detail="Uploaded video file is empty")
        with tempfile.NamedTemporaryFile(suffix=suffix, delete=False) as tmp:
            tmp.write(data)
            tmp_path = Path(tmp.name)
        try:
            return process_video_for_web(
                tmp_path,
                exercise_id=exercise_id,
                model_name=model_name,
                max_frames=max_frames,
                max_playback_frames=max_playback_frames,
            )
        finally:
            tmp_path.unlink(missing_ok=True)

    return app
