"""Unit tests for pose_eval.biomechanics and pose_eval.colab_server helpers."""

import unittest

from pose_eval.biomechanics import analyze_pose_sequence
from pose_eval.colab_server import SUPPORTED_MODELS, get_adapter
from pose_eval.contract import COMMON_12_KEYPOINTS, Keypoint, PoseFrame


def _pushup_frame(
    idx: int,
    *,
    elbow_deg: float,
    body_deg: float = 172.0,
    shoulder_y: float = 0.4,
) -> PoseFrame:
    # Build synthetic pose where shoulder->elbow is vertical and elbow->wrist forms elbow_deg.
    import math

    sh = (0.35, shoulder_y)
    el = (0.35, shoulder_y + 0.12)
    e2s = math.atan2(sh[1] - el[1], sh[0] - el[0])
    w_ang = e2s + math.radians(elbow_deg)
    wr = (el[0] + 0.12 * math.cos(w_ang), el[1] + 0.12 * math.sin(w_ang))
    hip = (0.55, shoulder_y + 0.02)
    h2s = math.atan2(sh[1] - hip[1], sh[0] - hip[0])
    leg_ang = h2s + math.radians(body_deg)
    kn = (hip[0] + 0.15 * math.cos(leg_ang), hip[1] + 0.15 * math.sin(leg_ang))
    an = (hip[0] + 0.30 * math.cos(leg_ang), hip[1] + 0.30 * math.sin(leg_ang))

    pts = {
        "left_shoulder": sh,
        "right_shoulder": sh,
        "left_elbow": el,
        "right_elbow": el,
        "left_wrist": wr,
        "right_wrist": wr,
        "left_hip": hip,
        "right_hip": hip,
        "left_knee": kn,
        "right_knee": kn,
        "left_ankle": an,
        "right_ankle": an,
    }
    kps = {
        name: Keypoint(x=pts[name][0], y=pts[name][1], confidence=0.95, visible=True)
        for name in COMMON_12_KEYPOINTS
    }
    return PoseFrame(
        frame_index=idx,
        timestamp_ms=idx * 50.0,
        keypoints=kps,
        bbox=(0.25, 0.3, 0.85, 0.7),
        exercise_id="pushups",
        camera_view="side",
        detected=True,
    )


class BiomechanicsAndServerTests(unittest.TestCase):
    def test_analyze_pushup_sequence_counts_rep_and_matches_schema(self) -> None:
        seq = [
            _pushup_frame(0, elbow_deg=170.0, shoulder_y=0.35),
            _pushup_frame(1, elbow_deg=80.0, shoulder_y=0.45),
            _pushup_frame(2, elbow_deg=78.0, shoulder_y=0.47),
            _pushup_frame(3, elbow_deg=168.0, shoulder_y=0.35),
        ]
        telemetry_list, report = analyze_pose_sequence(
            seq,
            exercise_key="pushups",
            model_name="mediapipe_lite",
        )
        self.assertEqual(len(telemetry_list), 4)
        self.assertEqual(telemetry_list[2]["summary"]["active_phase"], "down")
        self.assertEqual(telemetry_list[3]["summary"]["active_phase"], "lockout")
        self.assertEqual(telemetry_list[3]["live_metrics"][0]["anchor_landmark"], "leftElbow")
        self.assertEqual(report["kpis"]["reps_analyzed"], 1)
        self.assertEqual(report["kpis"]["frames_valid"], 4)
        self.assertFalse(report["kpis"]["is_calibrated"])
        self.assertEqual(len(report["next_session_action_items"]), 3)

    def test_analyze_front_lever_sequence(self) -> None:
        seq = [
            _pushup_frame(0, elbow_deg=170.0, body_deg=175.0, shoulder_y=0.45),
            _pushup_frame(1, elbow_deg=170.0, body_deg=175.0, shoulder_y=0.45),
        ]
        telemetry_list, report = analyze_pose_sequence(
            seq,
            exercise_key="front_lever",
            model_name="mediapipe_heavy",
        )
        self.assertTrue(telemetry_list[0]["exercise"]["is_hold_based"])
        self.assertEqual(telemetry_list[0]["summary"]["active_phase"], "hold")
        self.assertEqual(report["exercise_id"], "ai_pose_front_lever")

    def test_supported_models_validation(self) -> None:
        self.assertIn("mediapipe_lite", SUPPORTED_MODELS)
        with self.assertRaises(ValueError):
            get_adapter("invalid_model")


if __name__ == "__main__":
    unittest.main()
