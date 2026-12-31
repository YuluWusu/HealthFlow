#!/usr/bin/env python3
"""Reproducible read-only integrity audit for HealthFlow models, datasets, and tests.

Run from the repository root (Python stdlib only):
  python tools/experiments/dataset_integrity_audit.py
  python tools/experiments/dataset_integrity_audit.py --json
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def audit_models() -> list[dict]:
    results = []
    for rel in ["assets/models/front_lever_form.tflite", "assets/models/vn_food_lite0_v1.tflite"]:
        path = ROOT / rel
        if not path.is_file():
            results.append({"path": rel, "exists": False})
            continue
        data = path.read_bytes()
        results.append({
            "path": rel,
            "exists": True,
            "bytes": len(data),
            "magic": data[4:8].decode("ascii", errors="replace"),
            "sha256": hashlib.sha256(data).hexdigest(),
        })
    return results


def _macro_outliers(items: list[dict], cal_key: str, id_key: str = "id", name_key: str = "name") -> list[dict]:
    outliers = []
    for item in items:
        cal = item.get(cal_key)
        p, c, f = item.get("protein"), item.get("carbs"), item.get("fat")
        if not all(isinstance(v, (int, float)) for v in (cal, p, c, f)):
            continue
        est = 4 * p + 4 * c + 9 * f
        if abs(cal - est) > max(30, 0.25 * max(cal, 1)):
            outliers.append({
                "id": item.get(id_key),
                "name": item.get(name_key),
                "reported_kcal": cal,
                "atwater_est_kcal": round(est, 1),
                "delta_kcal": round(cal - est, 1),
            })
    return outliers


def audit_nutrition_datasets() -> dict:
    vn = json.loads((ROOT / "assets/data/vn_foods.json").read_text(encoding="utf-8"))
    rec = json.loads((ROOT / "assets/data/smart_recipes.json").read_text(encoding="utf-8"))
    ing = json.loads((ROOT / "assets/data/ingredients.json").read_text(encoding="utf-8"))
    dishes = (ROOT / "assets/models/vn_dishes.txt").read_text(encoding="utf-8").splitlines()

    return {
        "vn_foods": {
            "count": len(vn),
            "duplicate_ids": sum(v - 1 for v in Counter(x.get("id") for x in vn).values() if v > 1),
            "duplicate_names": sum(
                v - 1 for v in Counter(str(x.get("name", "")).strip().lower() for x in vn).values() if v > 1
            ),
            "empty_names": sum(1 for x in vn if not str(x.get("name", "")).strip()),
            "negative_calories": sum(1 for x in vn if (x.get("calories") or 0) < 0),
            "null_core_fields": {
                k: sum(1 for x in vn if x.get(k) is None)
                for k in ["calories", "protein", "fat", "carbs", "fiber", "servingGrams", "sodium", "sugar"]
            },
            "macro_kcal_outliers": _macro_outliers(vn, "calories"),
        },
        "smart_recipes": {
            "count": len(rec),
            "duplicate_ids": sum(v - 1 for v in Counter(x.get("id") for x in rec).values() if v > 1),
            "duplicate_titles": sum(
                v - 1 for v in Counter(str(x.get("name", "")).strip().lower() for x in rec).values() if v > 1
            ),
            "empty_ingredients": sum(1 for x in rec if not x.get("ingredients")),
            "empty_steps": sum(1 for x in rec if not x.get("steps")),
            "macro_kcal_outliers": _macro_outliers(rec, "caloriesPerServing"),
        },
        "ingredients": {
            "count": len(ing),
            "duplicate_ids": sum(v - 1 for v in Counter(x.get("id") for x in ing).values() if v > 1),
            "macro_kcal_outliers": _macro_outliers(ing, "calories"),
        },
        "vn_dishes_txt": {
            "count": len(dishes),
            "unique": len({d.strip() for d in dishes if d.strip()}),
            "blank_lines": sum(1 for d in dishes if not d.strip()),
        },
    }


def audit_health_knowledge() -> dict:
    kb = json.loads((ROOT / "assets/health/health_knowledge.json").read_text(encoding="utf-8"))
    rules = json.loads((ROOT / "assets/health/health_rules.json").read_text(encoding="utf-8"))
    reg = json.loads((ROOT / "assets/health/health_sources.json").read_text(encoding="utf-8"))

    chunks = kb["chunks"]
    rule_sources = rules["sources"]
    url_mismatches = sum(
        1 for s in reg["sources"] if s.get("source_url") != rule_sources.get(s["source_id"], {}).get("url")
    )
    total_rules = sum(len(m["rules"]) for m in rules["metrics"].values())

    return {
        "knowledge_version": kb.get("version"),
        "rule_set_version": rules.get("version"),
        "strategy": rules["evaluation"]["strategy"],
        "chunk_count": len(chunks),
        "duplicate_chunk_ids": len(chunks) - len({c["id"] for c in chunks}),
        "duplicate_chunk_texts": len(chunks) - len({c["text"].strip().lower() for c in chunks}),
        "rule_count": total_rules,
        "source_count": len(rule_sources),
        "registry_url_mismatches": url_mismatches,
        "null_pages": sum(1 for c in chunks if c["citation"].get("page") is None),
        "null_publication_dates": sum(1 for c in chunks if c["citation"].get("publication_date") is None),
        "verification_statuses": dict(Counter(c["citation"]["verification_status"] for c in chunks)),
    }


def audit_tests() -> dict:
    dart_files = sorted((ROOT / "test").glob("*.dart"))
    dart_calls = sum(
        len(re.findall(r"\btest(?:Widgets)?\s*\(", fp.read_text(encoding="utf-8"))) for fp in dart_files
    )
    other = {}
    for rel in [
        "workers/healthflow-api/test/worker.test.ts",
        "backend/usda.test.mjs",
        "tests/firestore-rules/firestore.rules.test.mjs",
        "web/portal/tests/nutrition.test.mjs",
    ]:
        fp = ROOT / rel
        if fp.is_file():
            other[rel] = len(re.findall(r"\btest\s*\(", fp.read_text(encoding="utf-8")))
    return {
        "dart_test_files": len(dart_files),
        "dart_static_test_calls": dart_calls,
        "other_test_calls": other,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Audit HealthFlow models, datasets, and test inventory.")
    parser.add_argument("--json", action="store_true", help="Emit JSON output.")
    args = parser.parse_args()

    report = {
        "models": audit_models(),
        "nutrition": audit_nutrition_datasets(),
        "health_knowledge": audit_health_knowledge(),
        "tests": audit_tests(),
    }

    if args.json:
        print(json.dumps(report, ensure_ascii=False, indent=2))
        return 0

    print("=== Models ===")
    for m in report["models"]:
        print(f"  {m['path']}: {m.get('bytes')} bytes | magic={m.get('magic')} | sha256={m.get('sha256')}")
    print("=== Nutrition Datasets ===")
    for name, info in report["nutrition"].items():
        print(f"  {name}: {info}")
    print("=== Health Knowledge ===")
    print(f"  {report['health_knowledge']}")
    print("=== Test Inventory ===")
    print(f"  {report['tests']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
