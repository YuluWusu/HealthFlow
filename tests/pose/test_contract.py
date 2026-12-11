"""Unit tests for pose_eval.contract."""

import math
import unittest

from pose_eval.contract import (
    COCO_17_NAMES,
    COCO_TO_MEDIAPIPE_INDEX,
    COMMON_12_KEYPOINTS,
    MEDIAPIPE_33_NAMES,
    Keypoint,
    calc_normalized_angle,
    extract_features_12,
    normalize_keypoints,
)


class ContractTests(unittest.TestCase):
    def test_mapping_tables_align(self) -> None:
        self.assertEqual(len(MEDIAPIPE_33_NAMES), 33)
        self.assertEqual(len(COCO_17_NAMES), 17)
        self.assertEqual(len(COMMON_12_KEYPOINTS), 12)
        for coco_idx, mp_idx in COCO_TO_MEDIAPIPE_INDEX.items():
            self.assertEqual(COCO_17_NAMES[coco_idx], MEDIAPIPE_33_NAMES[mp_idx])

    def test_normalize_mediapipe_33_strips_non_coco_and_checks_bounds(self) -> None:
        raw = [[0.5, 0.5, 0.9] for _ in range(33)]
        # Make right_wrist low confidence and left_ankle out-of-bounds.
        raw[16] = [0.4, 0.4, 0.3]
        raw[27] = [1.2, 0.8, 0.95]

        normalized = normalize_keypoints(raw, "mediapipe_33", min_confidence=0.5)
        self.assertEqual(set(normalized.keys()), set(COCO_17_NAMES))
        self.assertFalse(normalized["right_wrist"].visible)
        self.assertFalse(normalized["left_ankle"].visible)
        self.assertTrue(normalized["left_shoulder"].visible)

    def test_normalize_coco_17_from_pixels(self) -> None:
        raw = [[320.0, 240.0, 0.85] for _ in range(17)]
        normalized = normalize_keypoints(
            raw,
            "coco_17",
            image_width=640.0,
            image_height=480.0,
            coords_are_normalized=False,
        )
        self.assertAlmostEqual(normalized["nose"].x, 0.5)
        self.assertAlmostEqual(normalized["nose"].y, 0.5)
        self.assertTrue(normalized["nose"].visible)

    def test_normalize_rejects_invalid_inputs(self) -> None:
        with self.assertRaises(ValueError):
            normalize_keypoints([], "unknown_format")
        with self.assertRaises(ValueError):
            normalize_keypoints([[0.5, 0.5, 0.9]] * 17, "coco_17", coords_are_normalized=False, image_width=0.0, image_height=480.0)
        with self.assertRaises(ValueError):
            normalize_keypoints([[0.5, 0.5, 0.9]] * 10, "coco_17")

    def test_calc_normalized_angle_right_and_straight(self) -> None:
        self.assertAlmostEqual(calc_normalized_angle((0.0, 1.0), (0.0, 0.0), (1.0, 0.0)), 0.5, places=4)
        self.assertAlmostEqual(calc_normalized_angle((-1.0, 0.0), (0.0, 0.0), (1.0, 0.0)), 1.0, places=4)

    def test_extract_features_12_front_lever_horizontal_and_side_fallback(self) -> None:
        # Horizontal body at y=0.5; left side confident, right wrist low confidence -> mirrors elbow.
        kp = {
            "left_wrist": Keypoint(0.2, 0.3, 0.95, True),
            "left_elbow": Keypoint(0.2, 0.4, 0.95, True),
            "left_shoulder": Keypoint(0.2, 0.5, 0.95, True),
            "left_hip": Keypoint(0.5, 0.5, 0.95, True),
            "left_knee": Keypoint(0.7, 0.5, 0.95, True),
            "left_ankle": Keypoint(0.9, 0.5, 0.95, True),
            "right_wrist": Keypoint(0.1, 0.1, 0.1, False),
            "right_elbow": Keypoint(0.2, 0.4, 0.95, True),
            "right_shoulder": Keypoint(0.2, 0.5, 0.95, True),
            "right_hip": Keypoint(0.5, 0.5, 0.95, True),
            "right_knee": Keypoint(0.7, 0.5, 0.95, True),
            "right_ankle": Keypoint(0.9, 0.5, 0.95, True),
        }
        feats = extract_features_12(kp, min_confidence=0.5)
        self.assertEqual(len(feats), 12)
        # Straight arm (0.2,0.3)->(0.2,0.4)->(0.2,0.5) => 1.0; mirrored to right elbow.
        self.assertAlmostEqual(feats[0], 1.0, places=4)
        self.assertAlmostEqual(feats[1], 1.0, places=4)
        # Shoulder angle (elbow above shoulder, hip right) => 90 deg => 0.5
        self.assertAlmostEqual(feats[2], 0.5, places=4)
        # Straight hip & knee => ~1.0
        self.assertAlmostEqual(feats[4], 1.0, places=4)
        self.assertAlmostEqual(feats[6], 1.0, places=4)
        # Horizontal body => tilt sins and hip sag are 0.0
        for idx in range(8, 12):
            self.assertTrue(math.isclose(feats[idx], 0.0, abs_tol=1e-5))


if __name__ == "__main__":
    unittest.main()
