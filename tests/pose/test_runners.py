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
    def __init__(self) -> None:
        self.video_timestamps: list[int] = []
        self.image_calls = 0

    def detect(self, _frame: object) -> _FakeMpResult:
        self.image_calls += 1
        return _FakeMpResult([[_FakeLandmark(0.4 + 0.005 * i, 0.3 + 0.01 * i) for i in range(33)]])

    def detect_for_video(self, _frame: object, timestamp_ms: int) -> _FakeMpResult:
        self.video_timestamps.append(timestamp_ms)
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
    def __init__(self, sequence: list[tuple[list[list[list[float]]], list[list[float]], list[float]]]) -> None:
        self._sequence = sequence
        self._idx = 0

    def predict(self, _frame: object, **_kwargs: object) -> list[_FakeYoloResult]:
        kpts_xy, boxes_xyxy, box_confs = self._sequence[min(self._idx, len(self._sequence) - 1)]
        self._idx += 1
        confs = [[0.92] * 17 for _ in kpts_xy]
        return [_FakeYoloResult(_FakeKeypoints(kpts_xy, confs), _FakeBoxes(boxes_xyxy, box_confs))]


class RunnersTests(unittest.TestCase):
    def test_mediapipe_video_mode_and_save_metadata(self) -> None:
        fake_mp = _FakeMpLandmarker()
        adapter = MediaPipeLandmarkerAdapter(
            "pose_landmarker_heavy.task",
            model_name="mediapipe",
            running_mode="video",
            landmarker_override=fake_mp,
        )
        ticks = iter([0.0, 0.02, 0.02, 0.04, 0.04, 0.06])
        # Intentionally pass repeated timestamp 0.0 to ensure strict monotonicity.
        frames_input = [
            (0, 0.0, "frame0", 640, 480),
            (1, 0.0, "frame1", 640, 480),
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
        self.assertEqual(fake_mp.image_calls, 0)
        self.assertEqual(fake_mp.video_timestamps, [0, 1, 67])
        self.assertEqual(res.detection_rate, 1.0)
        self.assertEqual(len(res.features12_series), 3)
        self.assertEqual(res.metadata["running_mode"], "video")

        with tempfile.TemporaryDirectory() as tmp:
            pred_path, lat_path = save_inference_artifacts(res, tmp)
            loaded = json.loads(pred_path.read_text(encoding="utf-8"))
            self.assertEqual(len(loaded["frames"]), 3)
            self.assertEqual(PoseFrame.from_dict(loaded["frames"][0]).exercise_id, "pushups")
            lat_loaded = json.loads(lat_path.read_text(encoding="utf-8"))
            self.assertEqual(lat_loaded["metadata"]["running_mode"], "video")

    def test_yolo_adapter_locks_onto_foreground_subject_over_high_conf_bystander(self) -> None:
        # Person 0: small standing bystander in background with higher box confidence (0.95).
        # Person 1: large horizontal push-up athlete in foreground with lower box confidence (0.72).
        bystander = [[0.34, 0.15] for _ in range(17)]
        athlete_f0 = [[0.28 + 0.03 * i, 0.45] for i in range(17)]
        athlete_f1 = [[0.29 + 0.03 * i, 0.46] for i in range(17)]
        # On frame 1, bystander keeps high conf (0.98) and grows slightly, while athlete stays tracked by IoU.
        sequence = [
            (
                [bystander, athlete_f0],
                [[0.31, 0.05, 0.39, 0.35], [0.22, 0.35, 0.85, 0.78]],
                [0.95, 0.72],
            ),
            (
                [bystander, athlete_f1],
                [[0.30, 0.05, 0.42, 0.45], [0.23, 0.36, 0.84, 0.79]],
                [0.98, 0.65],
            ),
        ]
        adapter = YoloPoseAdapter(
            "yolo26n-pose.pt",
            model_name="yolo26",
            model_override=_FakeYoloModel(sequence),
        )
        f0 = adapter.predict_frame("f0", frame_index=0, timestamp_ms=0.0, image_width=640, image_height=480)
        f1 = adapter.predict_frame("f1", frame_index=1, timestamp_ms=33.3, image_width=640, image_height=480)

        self.assertTrue(f0.detected)
        self.assertAlmostEqual(f0.keypoints["nose"].x, 0.28)
        self.assertEqual(f0.bbox, (0.22, 0.35, 0.85, 0.78))
        self.assertAlmostEqual(f1.keypoints["nose"].x, 0.29)
        self.assertEqual(f1.bbox, (0.23, 0.36, 0.84, 0.79))


if __name__ == "__main__":
    unittest.main()
