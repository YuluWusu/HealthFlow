"""Unit tests for pose_eval.dataset, pose_eval.report, and CLI."""

import csv
import json
from pathlib import Path
import tempfile
import unittest

from pose_eval.__main__ import main as cli_main
from pose_eval.contract import COMMON_12_KEYPOINTS
from pose_eval.dataset import validate_manifest_records


class DatasetAndReportTests(unittest.TestCase):
    def test_validate_manifest_detects_subject_and_session_leakage(self) -> None:
        clean_rows = [
            {
                "sample_id": "s1",
                "exercise_id": "pushups",
                "subject_id": "subj_a",
                "session_id": "sess_1",
                "split": "train",
                "camera_view": "side",
            },
            {
                "sample_id": "s2",
                "exercise_id": "pushups",
                "subject_id": "subj_b",
                "session_id": "sess_2",
                "split": "test",
                "camera_view": "side",
            },
        ]
        ok = validate_manifest_records(clean_rows)
        self.assertTrue(ok.is_valid)
        self.assertEqual(ok.split_counts, {"test": 1, "train": 1, "val": 0})

        leaky_rows = list(clean_rows) + [
            {
                "sample_id": "s3",
                "exercise_id": "squat",
                "subject_id": "subj_a",
                "session_id": "sess_1",
                "split": "test",
                "camera_view": "front",
            }
        ]
        bad = validate_manifest_records(leaky_rows)
        self.assertFalse(bad.is_valid)
        self.assertTrue(any("Subject leakage" in e for e in bad.errors))
        self.assertTrue(any("Session leakage" in e for e in bad.errors))

    def test_validate_manifest_rejects_empty_and_duplicates(self) -> None:
        self.assertFalse(validate_manifest_records([]).is_valid)
        dup_rows = [
            {
                "sample_id": "s1",
                "exercise_id": "plank",
                "subject_id": "u1",
                "session_id": "x1",
                "split": "test",
                "camera_view": "side",
            },
            {
                "sample_id": "s1",
                "exercise_id": "plank",
                "subject_id": "u2",
                "session_id": "x2",
                "split": "train",
                "camera_view": "side",
            },
        ]
        res = validate_manifest_records(dup_rows)
        self.assertFalse(res.is_valid)
        self.assertTrue(any("Duplicate sample_id" in e for e in res.errors))

    def test_cli_validate_and_compare_end_to_end(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            manifest_path = root / "manifest.csv"
            with manifest_path.open("w", encoding="utf-8", newline="") as handle:
                writer = csv.DictWriter(
                    handle,
                    fieldnames=["sample_id", "exercise_id", "subject_id", "session_id", "split", "camera_view"],
                )
                writer.writeheader()
                writer.writerow(
                    {
                        "sample_id": "s1",
                        "exercise_id": "pushups",
                        "subject_id": "u1",
                        "session_id": "sess1",
                        "split": "test",
                        "camera_view": "side",
                    }
                )

            rc_val = cli_main(["validate-dataset", "--manifest", str(manifest_path)])
            self.assertEqual(rc_val, 0)

            kps = {
                name: {"x": 0.3 + 0.02 * i, "y": 0.4 + 0.02 * i, "confidence": 0.95, "visible": True}
                for i, name in enumerate(COMMON_12_KEYPOINTS)
            }
            frames_payload = {
                "frames": [
                    {
                        "frame_index": 0,
                        "timestamp_ms": 0.0,
                        "exercise_id": "pushups",
                        "bbox": [0.2, 0.2, 0.7, 0.8],
                        "keypoints": kps,
                    }
                ]
            }
            gt_path = root / "gt.json"
            pred_path = root / "pred.json"
            lat_path = root / "lat.json"
            out_md = root / "comparison.md"
            out_csv = root / "comparison.csv"

            gt_path.write_text(json.dumps(frames_payload), encoding="utf-8")
            pred_path.write_text(json.dumps(frames_payload), encoding="utf-8")
            lat_path.write_text(json.dumps([50.0, 20.0, 20.0, 20.0]), encoding="utf-8")

            rc_cmp = cli_main(
                [
                    "compare",
                    "--gt",
                    str(gt_path),
                    "--model",
                    f"mediapipe={pred_path},{lat_path}",
                    "--warmup",
                    "1",
                    "--out-md",
                    str(out_md),
                    "--out-csv",
                    str(out_csv),
                ]
            )
            self.assertEqual(rc_cmp, 0)
            md_text = out_md.read_text(encoding="utf-8")
            self.assertIn("mediapipe", md_text)
            self.assertIn("| 0.0 | 0.0 |", md_text)
            self.assertIn("50.0", out_csv.read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
