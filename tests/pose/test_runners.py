"""Unit tests for pose_eval.runners using lightweight fake MediaPipe and YOLO models."""

import json
from pathlib import Path
import tempfile
import unittest

from pose_eval.contract import PoseFrame
from pose_eval.runners import (
    MediaPipeLandmarkerAdapter,
    YoloPoseAdapter,
    run_pose_inference,
    save_inference_artifacts,
)


class _FakeLandmark:
    def __init__(self, x: float, y: float, visibility: float = 0.95) -> None:
        self.x = x
        self.y = y
        self.visibility = visibility


class _FakeMpResult:
    def __init__(self, landmarks: list[list[_FakeLandmark]]) -> None:
        self.pose_landmarks = landmarks


class _FakeMpLandmarker:
    def detect(self, _frame: object) -> _FakeMpResult:
        return _FakeMpResult([[_FakeLandmark(0.4 + 0.005 * i, 0.3 + 0.01 * i) for i in range(33)]])


class _FakeTensorList:
    def __init__(self, data: object) -> None:
        self._data = data

    def tolist(self) -> object:
        return self._data


class _FakeKeypoints:
    def __init__(self, xyn: object, conf: object) -> None:
        self.xyn = _FakeTensorList(xyn)
        self.conf = _FakeTensorList(conf)


class _FakeBoxes:
    def __init__(self, xyxyn: object, conf: object) -> None:
        self.xyxyn = _FakeTensorList(xyxyn)
        self.conf = _FakeTensorList(conf)


class _FakeYoloResult:
    def __init__(self, keypoints: _FakeKeypoints, boxes: _FakeBoxes) -> None:
        self.keypoints = keypoints
        self.boxes = boxes


class _FakeYoloModel:
    def predict(self, _frame: object, **_kwargs: object) -> list[_FakeYoloResult]:
        # Two persons: person 0 has lower box conf (0.4), person 1 has higher conf (0.95).
        p0 = [[0.1, 0.1] for _ in range(17)]
        p1 = [[0.5 + 0.01 * i, 0.4 + 0.01 * i] for i in range(17)]
        kpts = _FakeKeypoints([p0, p1], [[0.4] * 17, [0.92] * 17])
        boxes = _FakeBoxes([[0.05, 0.05, 0.2, 0.2], [0.4, 0.3, 0.8, 0.9]], [0.4, 0.95])
        return [_FakeYoloResult(kpts, boxes)]


class RunnersTests(unittest.TestCase):
    def test_mediapipe_adapter_and_inference_run_and_save(self) -> None:
        adapter = MediaPipeLandmarkerAdapter(
            "unused.task",
            model_name="mediapipe",
            landmarker_override=_FakeMpLandmarker(),
        )
        ticks = iter([0.0, 0.02, 0.02, 0.04, 0.04, 0.06])
        frames_input = [
            (0, 0.0, "frame0", 640, 480),
            (1, 33.3, "frame1", 640, 480),
            (2, 66.6, "frame2", 640, 480),
        ]
        res = run_pose_inference(
            adapter,
            frames_input,
            exercise_id="pushups",
            camera_view="side",
            warmup_count=1,
            clock=lambda: next(ticks),
        )
        self.assertEqual(res.detection_rate, 1.0)
        self.assertEqual(len(res.features12_series), 3)
        self.assertEqual(len(res.features12_series[0]), 12)
        self.assertIsNotNone(res.latency_summary)
        self.assertAlmostEqual(res.latency_summary.median_ms, 20.0, places=3)

        with tempfile.TemporaryDirectory() as tmp:
            pred_path, lat_path = save_inference_artifacts(res, tmp)
            loaded = json.loads(pred_path.read_text(encoding="utf-8"))
            self.assertEqual(len(loaded["frames"]), 3)
            parsed = PoseFrame.from_dict(loaded["frames"][0])
            self.assertEqual(parsed.exercise_id, "pushups")
            lat_loaded = json.loads(lat_path.read_text(encoding="utf-8"))
            self.assertEqual(len(lat_loaded["latency_ms"]), 3)

    def test_yolo_adapter_selects_highest_confidence_person(self) -> None:
        adapter = YoloPoseAdapter(
            "yolo26n-pose.pt",
            model_name="yolo26",
            model_override=_FakeYoloModel(),
        )
        frame = adapter.predict_frame(
            "frame0",
            frame_index=0,
            timestamp_ms=0.0,
            image_width=640,
            image_height=480,
        )
        self.assertTrue(frame.detected)
        self.assertAlmostEqual(frame.keypoints["nose"].x, 0.5)
        self.assertEqual(frame.bbox, (0.4, 0.3, 0.8, 0.9))


if __name__ == "__main__":
    unittest.main()
