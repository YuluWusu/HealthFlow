"""Unit tests for pose_eval.metrics."""

import unittest

from pose_eval.contract import COMMON_12_KEYPOINTS, Keypoint, PoseFrame
from pose_eval.metrics import (
    compute_oks,
    compute_sequence_jitter,
    evaluate_model_run,
    summarize_latency_ms,
)


def _make_frame(
    frame_index: int,
    dx: float = 0.0,
    confidence: float = 0.9,
    detected: bool = True,
    exercise_id: str = "pushups",
    drop_keypoint: str | None = None,
) -> PoseFrame:
    kps = {}
    for i, name in enumerate(COMMON_12_KEYPOINTS):
        if name == drop_keypoint:
            continue
        x = 0.25 + 0.04 * (i % 4) + dx
        y = 0.25 + 0.15 * (i // 4)
        kps[name] = Keypoint(x=x, y=y, confidence=confidence, visible=confidence >= 0.5)
    return PoseFrame(
        frame_index=frame_index,
        timestamp_ms=frame_index * 33.3,
        keypoints=kps,
        bbox=(0.2, 0.2, 0.7, 0.8),
        exercise_id=exercise_id,
        detected=detected,
    )


class MetricsTests(unittest.TestCase):
    def test_oks_perfect_and_offset(self) -> None:
        gt = _make_frame(0)
        perfect = _make_frame(0)
        shifted = _make_frame(0, dx=0.05)

        self.assertAlmostEqual(compute_oks(gt, perfect) or 0.0, 1.0, places=6)
        shifted_oks = compute_oks(gt, shifted)
        self.assertIsNotNone(shifted_oks)
        self.assertLess(shifted_oks or 1.0, 1.0)

    def test_oks_handles_missing_and_zero_scale(self) -> None:
        gt = _make_frame(0)
        missed = _make_frame(0, detected=False)
        self.assertEqual(compute_oks(gt, missed), 0.0)

        zero_scale_gt = PoseFrame(frame_index=0, timestamp_ms=0.0, bbox=(0.2, 0.2, 0.2, 0.2))
        self.assertIsNone(compute_oks(zero_scale_gt, gt))

    def test_sequence_jitter_and_flicker(self) -> None:
        static_seq = [_make_frame(0), _make_frame(1), _make_frame(2)]
        static_summary = compute_sequence_jitter(static_seq)
        self.assertAlmostEqual(static_summary.mean_jitter, 0.0)
        self.assertAlmostEqual(static_summary.flicker_rate, 0.0)

        noisy_seq = [
            _make_frame(0, dx=0.0),
            _make_frame(1, dx=0.02, drop_keypoint="left_wrist"),
            _make_frame(2, dx=0.0),
        ]
        noisy_summary = compute_sequence_jitter(noisy_seq)
        self.assertGreater(noisy_summary.mean_jitter, 0.0)
        self.assertGreater(noisy_summary.flicker_rate, 0.0)
        self.assertEqual(noisy_summary.transition_count, 24)

    def test_summarize_latency_ms_trims_warmup(self) -> None:
        samples = [100.0, 90.0] + [20.0] * 18 + [40.0, 50.0]
        summary = summarize_latency_ms(samples, warmup_count=2)
        self.assertEqual(summary.sample_count, 20)
        self.assertAlmostEqual(summary.median_ms, 20.0)
        self.assertAlmostEqual(summary.p95_ms, 40.0)
        self.assertAlmostEqual(summary.min_ms, 20.0)
        self.assertAlmostEqual(summary.max_ms, 50.0)
        self.assertGreater(summary.fps, 40.0)

        with self.assertRaises(ValueError):
            summarize_latency_ms([10.0, 20.0], warmup_count=5)

    def test_evaluate_model_run_aggregates_per_exercise(self) -> None:
        gt = [_make_frame(0, exercise_id="pushups"), _make_frame(1, exercise_id="squat")]
        pred = [_make_frame(0, dx=0.0), _make_frame(1, dx=0.02, drop_keypoint="right_ankle")]
        summary = evaluate_model_run(
            "mediapipe",
            gt,
            pred,
            latency_samples_ms=[50.0] + [25.0] * 5,
            warmup_count=1,
        )
        self.assertEqual(summary.frame_count, 2)
        self.assertAlmostEqual(summary.pose_detection_rate, 1.0)
        self.assertAlmostEqual(summary.keypoint_recall, 23 / 24)
        self.assertAlmostEqual(summary.per_exercise_oks["pushups"], 1.0)
        self.assertLess(summary.per_exercise_oks["squat"], 1.0)
        self.assertIsNotNone(summary.latency)
        self.assertAlmostEqual(summary.latency.fps, 40.0)


if __name__ == "__main__":
    unittest.main()
