#!/usr/bin/env python3
"""Unit tests for tools/report/verify_report_v3.py (TDD RED -> GREEN)."""

from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import verify_report_v3 as verifier  # noqa: E402


def _base_facts() -> dict[str, object]:
    return {
        "app_version": "3.0.0+12",
        "db_version": 5,
        "screens": 51,
        "services": 28,
        "design_system": 12,
        "kb_chunks": 46,
        "kb_sources": 20,
        "kb_rules": 32,
        "vn_foods": 1000,
        "smart_recipes": 63,
        "ingredients": 57,
        "vn_dishes": 30,
        "calisthenics_exercises": 109,
        "dart_test_files": 60,
        "dart_test_calls": 546,
        "worker_tests": 11,
        "firestore_tests": 7,
        "proxy_tests": 2,
        "portal_tests": 7,
        "total_static_tests": 573,
    }


def _populate_valid_report(repo_root: Path) -> Path:
    report_dir = repo_root / "docs" / "report"
    report_dir.mkdir(parents=True, exist_ok=True)
    target_doc = repo_root / "firestore.rules"
    target_doc.write_text("rules_version = '2';\n", encoding="utf-8")

    summary = (
        "# Báo cáo HealthFlow v3.0.0+12\n\n"
        "- Schema SQLite: `kDbVersion = 5` (v5)\n"
        "- Quy mô: 51 màn hình, 28 service, 12 tệp design_system\n"
        "- Tri thức sức khỏe: 46 chunks, 20 nguồn, 32 rules (chưa được bác sĩ thẩm định)\n"
        "- Dinh dưỡng: 1.000 món, 63 công thức, 57 nguyên liệu, 30 lớp món\n"
        "- Calisthenics: 109 bài tập\n"
        "- Kiểm thử tĩnh: 60 file Dart (546 test), 11 Worker, 7 Firestore, 2 proxy, 7 Web Portal = 573 test\n"
        "- SUS: ngoài phạm vi hồ sơ này\n\n"
        "Xem [firestore.rules](../../firestore.rules) và [README](./README.md) hoặc [Docs](https://example.com).\n\n"
        "```mermaid\n"
        "flowchart TD\n"
        '  A["Flutter App"] --> B["Cloudflare Worker"]\n'
        "```\n\n"
        "```mermaid\n"
        "sequenceDiagram\n"
        "  participant U as User\n"
        "  U->>W: Request\n"
        "```\n"
    )
    for name in verifier.REQUIRED_REPORT_FILES:
        (report_dir / name).write_text(summary, encoding="utf-8")
    return report_dir


class VerifyReportV3Tests(unittest.TestCase):
    def test_passes_on_valid_report_fixture(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            report_dir = _populate_valid_report(root)
            errors = verifier.verify_report_dir(report_dir, root, _base_facts())
            self.assertEqual(errors, [])

    def test_detects_missing_and_empty_report_files(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            report_dir = _populate_valid_report(root)
            (report_dir / "03-kien-truc-bao-mat.md").unlink()
            (report_dir / "01-tong-quan-va-nang-cap-v3.md").write_text("   \n", encoding="utf-8")
            errors = verifier.verify_report_dir(report_dir, root, _base_facts())
            joined = "\n".join(errors)
            self.assertIn("03-kien-truc-bao-mat.md", joined)
            self.assertIn("01-tong-quan-va-nang-cap-v3.md", joined)

    def test_detects_broken_and_escaping_relative_links(self) -> None:
        with tempfile.TemporaryDirectory() as outer:
            outer_path = Path(outer)
            outside_file = outer_path / "outside.md"
            outside_file.write_text("# Outside\n", encoding="utf-8")
            root = outer_path / "repo"
            report_dir = _populate_valid_report(root)
            doc = report_dir / "02-kien-truc-he-thong-va-du-lieu.md"
            doc.write_text(
                doc.read_text(encoding="utf-8")
                + "\n[Missing](./does-not-exist.md)\n[Escape](../../../outside.md)\n"
                + "```markdown\n[IgnoreInCode](./not-a-real-file.md)\n```\n",
                encoding="utf-8",
            )
            errors = verifier.verify_report_dir(report_dir, root, _base_facts())
            joined = "\n".join(errors)
            self.assertIn("broken relative link: ./does-not-exist.md", joined)
            self.assertIn("escapes repo root: ../../../outside.md", joined)
            self.assertNotIn("./not-a-real-file.md", joined)

    def test_detects_metric_drift_against_expected_facts(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            report_dir = _populate_valid_report(root)
            for name in verifier.REQUIRED_REPORT_FILES:
                p = report_dir / name
                p.write_text(
                    p.read_text(encoding="utf-8").replace("546", "518").replace("573", "536"),
                    encoding="utf-8",
                )
            errors = verifier.verify_report_dir(report_dir, root, _base_facts())
            joined = "\n".join(errors)
            self.assertIn("546", joined)
            self.assertIn("573", joined)

    def test_detects_secret_patterns(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            report_dir = _populate_valid_report(root)
            doc = report_dir / "03-kien-truc-bao-mat.md"
            fake_gkey = "AIza" + "0" * 35
            fake_jwt = "Bearer " + "eyJ" + "a" * 24 + "." + "b" * 20
            doc.write_text(
                doc.read_text(encoding="utf-8") + f"\n{fake_gkey}\n{fake_jwt}\n",
                encoding="utf-8",
            )
            errors = verifier.verify_report_dir(report_dir, root, _base_facts())
            joined = "\n".join(errors).lower()
            self.assertIn("secret", joined)

    def test_detects_invalid_mermaid_blocks(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            report_dir = _populate_valid_report(root)
            (report_dir / "02-kien-truc-he-thong-va-du-lieu.md").write_text(
                "# Arch\n```mermaid\ngantt\n  title Bad\n```\n",
                encoding="utf-8",
            )
            (report_dir / "03-kien-truc-bao-mat.md").write_text(
                "# Sec\n```mermaid\nflowchart TD\n  A --> B\n",
                encoding="utf-8",
            )
            errors = verifier.verify_report_dir(report_dir, root, _base_facts())
            joined = "\n".join(errors).lower()
            self.assertIn("gantt", joined)
            self.assertIn("unclosed", joined)

    def test_detects_forbidden_overclaims(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            report_dir = _populate_valid_report(root)
            doc = report_dir / "06-kiem-thu-thuc-nghiem-va-gioi-han.md"
            doc.write_text(
                doc.read_text(encoding="utf-8")
                + "\nKết quả khảo sát SUS đạt 82 điểm.\nHệ thống đã được bác sĩ thẩm định lâm sàng.\n",
                encoding="utf-8",
            )
            errors = verifier.verify_report_dir(report_dir, root, _base_facts())
            joined = "\n".join(errors).lower()
            self.assertIn("overclaim", joined)


if __name__ == "__main__":
    unittest.main()
