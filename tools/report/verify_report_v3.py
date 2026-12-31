#!/usr/bin/env python3
"""Verify HealthFlow v3.0.0+12 report docs against live repository facts.

Run from the repository root (Python stdlib only):
  python tools/report/verify_report_v3.py
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_REPORT_DIR = ROOT / "docs" / "report"

REQUIRED_REPORT_FILES: tuple[str, ...] = (
    "README.md",
    "01-tong-quan-va-nang-cap-v3.md",
    "02-kien-truc-he-thong-va-du-lieu.md",
    "03-kien-truc-bao-mat.md",
    "04-kho-tri-thuc-suc-khoe-46-chunks.md",
    "05-web-portal-va-phan-phoi.md",
    "06-kiem-thu-thuc-nghiem-va-gioi-han.md",
    "07-phu-luc-truy-vet.md",
)

SUPPORTED_MERMAID_HEADERS: tuple[str, ...] = (
    "flowchart",
    "graph",
    "sequenceDiagram",
    "stateDiagram-v2",
    "stateDiagram",
    "classDiagram",
    "erDiagram",
    "xychart-beta",
)

LINK_RE = re.compile(r"\[[^\]]+\]\(([^)#]+)(?:#[^)]*)?\)")
FENCE_BLOCK_RE = re.compile(r"```.*?```", re.DOTALL)
SECRET_PATTERNS: tuple[tuple[str, re.Pattern[str]], ...] = (
    ("Google API key", re.compile(r"AIza[0-9A-Za-z_\-]{30,}")),
    ("Bearer JWT", re.compile(r"Bearer\s+eyJ[0-9A-Za-z_\-]{10,}\.[0-9A-Za-z_\-]{10,}")),
    ("Raw API key assignment", re.compile(r"(?:GEMINI_API_KEY|USDA_API_KEY|CLOUDFLARE_API_TOKEN)\s*[:=]\s*['\"]?[A-Za-z0-9_\-]{20,}")),
)
OVERCLAIM_PATTERNS: tuple[tuple[str, re.Pattern[str]], ...] = (
    ("SUS result claim", re.compile(r"khảo sát\s+SUS\s+đạt", re.IGNORECASE)),
    ("Clinical approval claim", re.compile(r"đã được bác sĩ thẩm định(?:\s+lâm sàng)?", re.IGNORECASE)),
)


def _count_test_calls(path: Path, pattern: str) -> int:
    if not path.is_file():
        return 0
    return len(re.findall(pattern, path.read_text(encoding="utf-8")))


def collect_live_facts(repo_root: Path = ROOT) -> dict[str, object]:
    """Read authoritative project counts and versions directly from repo files."""
    pubspec = (repo_root / "pubspec.yaml").read_text(encoding="utf-8")
    ver_match = re.search(r"^version:\s*([^\s#]+)", pubspec, re.MULTILINE)
    app_version = ver_match.group(1) if ver_match else ""

    db_conv = (repo_root / "lib/data/db/db_conventions.dart").read_text(encoding="utf-8")
    db_match = re.search(r"kDbVersion\s*=\s*(\d+)", db_conv)
    db_version = int(db_match.group(1)) if db_match else 0

    kb = json.loads((repo_root / "assets/health/health_knowledge.json").read_text(encoding="utf-8"))
    rules = json.loads((repo_root / "assets/health/health_rules.json").read_text(encoding="utf-8"))
    vn_foods = json.loads((repo_root / "assets/data/vn_foods.json").read_text(encoding="utf-8"))
    recipes = json.loads((repo_root / "assets/data/smart_recipes.json").read_text(encoding="utf-8"))
    ingredients = json.loads((repo_root / "assets/data/ingredients.json").read_text(encoding="utf-8"))
    dishes = [d for d in (repo_root / "assets/models/vn_dishes.txt").read_text(encoding="utf-8").splitlines() if d.strip()]
    catalog = json.loads((repo_root / "web/portal/public/data/calisthenics_catalog.json").read_text(encoding="utf-8"))

    dart_files = sorted((repo_root / "test").glob("*.dart"))
    dart_calls = sum(_count_test_calls(fp, r"\btest(?:Widgets)?\s*\(") for fp in dart_files)
    worker_tests = _count_test_calls(repo_root / "workers/healthflow-api/test/worker.test.ts", r"\btest\s*\(")
    firestore_tests = _count_test_calls(repo_root / "tests/firestore-rules/firestore.rules.test.mjs", r"\btest\s*\(")
    proxy_tests = _count_test_calls(repo_root / "backend/usda.test.mjs", r"\btest\s*\(")
    portal_tests = _count_test_calls(repo_root / "web/portal/tests/nutrition.test.mjs", r"\btest\s*\(")

    return {
        "app_version": app_version,
        "db_version": db_version,
        "screens": len(list((repo_root / "lib/screens").rglob("*.dart"))),
        "services": len(list((repo_root / "lib/services").rglob("*.dart"))),
        "design_system": len(list((repo_root / "lib/design_system").rglob("*.dart"))),
        "kb_chunks": len(kb["chunks"]),
        "kb_sources": len(rules["sources"]),
        "kb_rules": sum(len(m["rules"]) for m in rules["metrics"].values()),
        "vn_foods": len(vn_foods),
        "smart_recipes": len(recipes),
        "ingredients": len(ingredients),
        "vn_dishes": len(dishes),
        "calisthenics_exercises": len(catalog["exercises"]),
        "dart_test_files": len(dart_files),
        "dart_test_calls": dart_calls,
        "worker_tests": worker_tests,
        "firestore_tests": firestore_tests,
        "proxy_tests": proxy_tests,
        "portal_tests": portal_tests,
        "total_static_tests": dart_calls + worker_tests + firestore_tests + proxy_tests + portal_tests,
    }


def _check_required_files(report_dir: Path) -> list[str]:
    errors: list[str] = []
    for name in REQUIRED_REPORT_FILES:
        path = report_dir / name
        if not path.is_file():
            errors.append(f"Missing report file: {name}")
        elif not path.read_text(encoding="utf-8").strip():
            errors.append(f"Empty report file: {name}")
    return errors


def _check_relative_links(doc_path: Path, repo_root: Path) -> list[str]:
    errors: list[str] = []
    text = FENCE_BLOCK_RE.sub("", doc_path.read_text(encoding="utf-8"))
    resolved_root = repo_root.resolve()
    for raw_target in LINK_RE.findall(text):
        cleaned = raw_target.strip()
        if not cleaned or cleaned.startswith(("http://", "https://", "mailto:", "file://")):
            continue
        target = (doc_path.parent / cleaned).resolve()
        if resolved_root not in (*target.parents, target):
            errors.append(f"{doc_path.name}: relative link escapes repo root: {cleaned}")
        elif not target.exists():
            errors.append(f"{doc_path.name}: broken relative link: {cleaned}")
    return errors


def _check_mermaid_blocks(doc_path: Path) -> list[str]:
    errors: list[str] = []
    lines = doc_path.read_text(encoding="utf-8").splitlines()
    in_mermaid = False
    block_lines: list[str] = []
    for line in lines:
        stripped = line.strip()
        if not in_mermaid and stripped == "```mermaid":
            in_mermaid = True
            block_lines = []
        elif in_mermaid and stripped == "```":
            first = next((ln.strip() for ln in block_lines if ln.strip()), "")
            if not first:
                errors.append(f"{doc_path.name}: empty mermaid block")
            elif not any(first.startswith(hdr) for hdr in SUPPORTED_MERMAID_HEADERS):
                errors.append(f"{doc_path.name}: unsupported mermaid diagram header: {first}")
            in_mermaid = False
        elif in_mermaid:
            block_lines.append(line)
    if in_mermaid:
        errors.append(f"{doc_path.name}: unclosed mermaid fence")
    return errors


def _check_secrets_and_overclaims(doc_path: Path) -> list[str]:
    errors: list[str] = []
    text = doc_path.read_text(encoding="utf-8")
    for label, pattern in SECRET_PATTERNS:
        if pattern.search(text):
            errors.append(f"{doc_path.name}: potential secret leaked ({label})")
    for label, pattern in OVERCLAIM_PATTERNS:
        if pattern.search(text):
            errors.append(f"{doc_path.name}: forbidden overclaim detected ({label})")
    return errors


def _check_required_facts(combined_text: str, facts: dict[str, object]) -> list[str]:
    errors: list[str] = []
    normalized = combined_text.replace("1.000", "1000").replace(",", ".")
    required_tokens = [
        ("app_version", str(facts["app_version"])),
        ("db_version", f"v{facts['db_version']}"),
        ("screens", str(facts["screens"])),
        ("services", str(facts["services"])),
        ("design_system", str(facts["design_system"])),
        ("kb_chunks", str(facts["kb_chunks"])),
        ("kb_sources", str(facts["kb_sources"])),
        ("kb_rules", str(facts["kb_rules"])),
        ("vn_foods", str(facts["vn_foods"])),
        ("smart_recipes", str(facts["smart_recipes"])),
        ("ingredients", str(facts["ingredients"])),
        ("vn_dishes", str(facts["vn_dishes"])),
        ("calisthenics_exercises", str(facts["calisthenics_exercises"])),
        ("dart_test_files", str(facts["dart_test_files"])),
        ("dart_test_calls", str(facts["dart_test_calls"])),
        ("worker_tests", str(facts["worker_tests"])),
        ("firestore_tests", str(facts["firestore_tests"])),
        ("proxy_tests", str(facts["proxy_tests"])),
        ("portal_tests", str(facts["portal_tests"])),
        ("total_static_tests", str(facts["total_static_tests"])),
    ]
    for key, token in required_tokens:
        haystack = normalized if key == "vn_foods" else combined_text
        prefix = r"v?" if key == "app_version" else ""
        if not re.search(rf"(?<![0-9A-Za-z_]){prefix}{re.escape(token)}(?![0-9A-Za-z_])", haystack):
            errors.append(f"Missing live fact {key}={token} in report")
    return errors


def verify_report_dir(report_dir: Path, repo_root: Path, facts: dict[str, object]) -> list[str]:
    """Validate completeness, links, Mermaid blocks, secrets, overclaims, and live facts."""
    errors = _check_required_files(report_dir)
    combined_parts: list[str] = []
    for name in REQUIRED_REPORT_FILES:
        path = report_dir / name
        if not path.is_file():
            continue
        combined_parts.append(path.read_text(encoding="utf-8"))
        errors.extend(_check_relative_links(path, repo_root))
        errors.extend(_check_mermaid_blocks(path))
        errors.extend(_check_secrets_and_overclaims(path))
    if combined_parts:
        errors.extend(_check_required_facts("\n".join(combined_parts), facts))
    return errors


def main() -> int:
    facts = collect_live_facts(ROOT)
    errors = verify_report_dir(DEFAULT_REPORT_DIR, ROOT, facts)
    if errors:
        print(f"FAIL: {len(errors)} issue(s) found in {DEFAULT_REPORT_DIR}:", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1
    print(f"OK: {len(REQUIRED_REPORT_FILES)} report files verified against live facts ({facts['app_version']}, {facts['total_static_tests']} static tests).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
