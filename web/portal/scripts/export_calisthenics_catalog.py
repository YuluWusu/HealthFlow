#!/usr/bin/env python3
"""Reproducibly export HealthFlow's Calisthenics catalogue from Dart sources.

Reads:
  - lib/data/exercise_catalog_source.dart
  - lib/data/calisthenics_catalog.dart
  - assets/images/exercise/

Writes:
  - web/portal/public/data/calisthenics_catalog.json
  - web/portal/public/images/exercise/*.png (exercise_*.png + workout_unified.png)

Usage:
  python web/portal/scripts/export_calisthenics_catalog.py
"""

from __future__ import annotations

import json
import re
import shutil
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
EXERCISE_SOURCE = ROOT / "lib" / "data" / "exercise_catalog_source.dart"
CATALOG_SOURCE = ROOT / "lib" / "data" / "calisthenics_catalog.dart"
IMAGE_SOURCE_DIR = ROOT / "assets" / "images" / "exercise"
PORTAL_DATA_OUT = ROOT / "web" / "portal" / "public" / "data" / "calisthenics_catalog.json"
PORTAL_IMG_DIR = ROOT / "web" / "portal" / "public" / "images" / "exercise"


def extract_balanced(text: str, open_idx: int, open_ch: str, close_ch: str) -> tuple[str, int]:
    """Extract balanced block starting at open_idx while respecting Dart string literals."""
    depth = 0
    i = open_idx
    n = len(text)
    in_quote: str | None = None
    while i < n:
        ch = text[i]
        if in_quote:
            if ch == "\\":
                i += 2
                continue
            if ch == in_quote:
                in_quote = None
        else:
            if ch in ("'", '"'):
                in_quote = ch
            elif ch == "/" and i + 1 < n and text[i + 1] == "/":
                nl = text.find("\n", i)
                i = n if nl == -1 else nl + 1
                continue
            elif ch == open_ch:
                depth += 1
            elif ch == close_ch:
                depth -= 1
                if depth == 0:
                    return text[open_idx + 1 : i], i
        i += 1
    raise ValueError(f"Unbalanced {open_ch}{close_ch} starting at index {open_idx}")


def find_string_field(block: str, name: str) -> str | None:
    pattern = re.compile(rf"\b{re.escape(name)}\s*:\s*'((?:\\.|[^'\\])*)'")
    m = pattern.search(block)
    if not m:
        pattern_dbl = re.compile(rf'\b{re.escape(name)}\s*:\s*"((?:\\.|[^"\\])*)"')
        m = pattern_dbl.search(block)
    if not m:
        return None
    val = m.group(1)
    return val.replace("\\'", "'").replace('\\"', '"').replace("\\n", "\n")


def find_number_field(block: str, name: str) -> float | int | None:
    m = re.search(rf"\b{re.escape(name)}\s*:\s*(-?\d+(?:\.\d+)?)", block)
    if not m:
        return None
    raw = m.group(1)
    return float(raw) if "." in raw else int(raw)


def find_bool_field(block: str, name: str) -> bool | None:
    m = re.search(rf"\b{re.escape(name)}\s*:\s*(true|false)\b", block)
    if not m:
        return None
    return m.group(1) == "true"


def find_string_list_field(block: str, name: str) -> list[str]:
    m = re.search(rf"\b{re.escape(name)}\s*:\s*(?:const\s*)?\[", block)
    if not m:
        return []
    inner, _ = extract_balanced(block, m.end() - 1, "[", "]")
    items: list[str] = []
    for sm in re.finditer(r"'((?:\\.|[^'\\])*)'|\"((?:\\.|[^\"\\])*)\"", inner):
        raw = sm.group(1) if sm.group(1) is not None else sm.group(2)
        items.append(raw.replace("\\'", "'").replace('\\"', '"'))
    return items


def parse_calls(text: str, symbol: str) -> list[str]:
    blocks: list[str] = []
    for m in re.finditer(rf"\b{re.escape(symbol)}\s*\(", text):
        inner, _ = extract_balanced(text, m.end() - 1, "(", ")")
        blocks.append(inner)
    return blocks


def copy_exercise_images() -> set[str]:
    PORTAL_IMG_DIR.mkdir(parents=True, exist_ok=True)
    copied: set[str] = set()
    for src in sorted(IMAGE_SOURCE_DIR.glob("*.png")):
        if src.name.startswith("exercise_") or src.name == "workout_unified.png":
            dst = PORTAL_IMG_DIR / src.name
            shutil.copy2(src, dst)
            copied.add(src.name)
    return copied


def parse_exercises(available_images: set[str]) -> list[dict]:
    text = EXERCISE_SOURCE.read_text(encoding="utf-8")
    difficulty_map = {
        "WorkoutIntensity.light": "beginner",
        "WorkoutIntensity.moderate": "intermediate",
        "WorkoutIntensity.intense": "advanced",
    }
    difficulty_label = {
        "beginner": "Cơ bản",
        "intermediate": "Trung cấp",
        "advanced": "Nâng cao",
    }
    exercises: list[dict] = []
    seen: set[str] = set()

    for block in parse_calls(text, "ExerciseItem"):
        ex_id = find_string_field(block, "id")
        if not ex_id:
            continue
        assert ex_id not in seen, f"Duplicate exercise ID: {ex_id}"
        seen.add(ex_id)

        diff_m = re.search(r"\bdifficulty\s*:\s*(WorkoutIntensity\.\w+)", block)
        diff_key = difficulty_map.get(diff_m.group(1), "intermediate") if diff_m else "intermediate"

        candidate_img = f"exercise_{ex_id}.png"
        if candidate_img in available_images:
            img_rel = f"images/exercise/{candidate_img}"
            has_specific_img = True
        else:
            img_rel = "images/exercise/workout_unified.png"
            has_specific_img = False

        exercises.append({
            "id": ex_id,
            "name": find_string_field(block, "name") or ex_id,
            "englishName": find_string_field(block, "englishName") or "",
            "muscleGroup": find_string_field(block, "muscleGroup") or "",
            "secondaryMuscles": find_string_list_field(block, "secondaryMuscles"),
            "defaultReps": find_string_field(block, "defaultReps") or "",
            "met": find_number_field(block, "met") or 0,
            "difficulty": diff_key,
            "difficultyLabel": difficulty_label[diff_key],
            "image": img_rel,
            "hasSpecificImage": has_specific_img,
            "steps": find_string_list_field(block, "steps"),
            "breathingTip": find_string_field(block, "breathingTip") or "",
            "commonMistake": find_string_field(block, "commonMistake") or "",
        })
    return exercises


def parse_skill_trees(section_text: str, category: str) -> list[dict]:
    trees: list[dict] = []
    for tree_block in parse_calls(section_text, "CalisthenicsSkillTree"):
        steps: list[dict] = []
        steps_m = re.search(r"\bsteps\s*:\s*(?:const\s*)?\[", tree_block)
        if steps_m:
            steps_inner, _ = extract_balanced(tree_block, steps_m.end() - 1, "[", "]")
            for step_block in parse_calls(steps_inner, "SkillProgressionStep"):
                steps.append({
                    "id": find_string_field(step_block, "id") or "",
                    "level": find_number_field(step_block, "level") or 0,
                    "name": find_string_field(step_block, "name") or "",
                    "englishName": find_string_field(step_block, "englishName") or "",
                    "targetStandard": find_string_field(step_block, "targetStandard") or "",
                    "targetValue": find_number_field(step_block, "targetValue") or 0,
                    "isHold": bool(find_bool_field(step_block, "isHold")),
                    "met": find_number_field(step_block, "met") or 7.0,
                    "exerciseId": find_string_field(step_block, "exerciseId") or "",
                    "formCues": find_string_list_field(step_block, "formCues"),
                    "commonMistake": find_string_field(step_block, "commonMistake") or "",
                    "requiredDays": find_number_field(step_block, "requiredDays") or 14,
                    "isMasterUpgrade": bool(find_bool_field(step_block, "isMasterUpgrade")),
                })
        trees.append({
            "id": find_string_field(tree_block, "id") or "",
            "title": find_string_field(tree_block, "name") or "",
            "vietnameseTitle": find_string_field(tree_block, "vietnameseTitle") or "",
            "focusTag": find_string_field(tree_block, "focusTag") or "",
            "subtitle": find_string_field(tree_block, "summary") or "",
            "category": category,
            "isStatic": category == "static",
            "stepCount": len(steps),
            "steps": steps,
        })
    return trees


def parse_presets(section_text: str, category: str) -> list[dict]:
    presets: list[dict] = []
    for block in parse_calls(section_text, "CalisthenicsPresetWorkout"):
        drills = []
        for dm in re.finditer(r"_drill\s*\(", block):
            di, _ = extract_balanced(block, dm.end() - 1, "(", ")")
            strings = [m.group(1) if m.group(1) is not None else m.group(2)
                       for m in re.finditer(r"'((?:\\.|[^'\\])*)'|\"((?:\\.|[^\"\\])*)\"", di)]
            if len(strings) >= 4:
                met_m = re.search(r"met\s*:\s*(\d+(?:\.\d+)?)", di)
                drills.append({
                    "exerciseId": strings[0],
                    "name": strings[1],
                    "reps": strings[2],
                    "muscleGroup": strings[3],
                    "met": float(met_m.group(1)) if met_m else 7.0,
                })
        presets.append({
            "id": find_string_field(block, "id") or "",
            "title": find_string_field(block, "title") or "",
            "subtitle": find_string_field(block, "subtitle") or "",
            "category": category,
            "focusCategory": find_string_field(block, "category") or "",
            "restSeconds": find_number_field(block, "restSeconds") or 0,
            "drillCount": len(drills),
            "drills": drills,
        })
    return presets


def slice_section(text: str, start_marker: str, end_marker: str | None) -> str:
    s = text.index(start_marker)
    if end_marker is None:
        return text[s:]
    e = text.index(end_marker, s + len(start_marker))
    return text[s:e]


def main() -> None:
    copied_images = copy_exercise_images()
    exercises = parse_exercises(copied_images)

    cal_text = CATALOG_SOURCE.read_text(encoding="utf-8")
    static_sec = slice_section(
        cal_text,
        "static final List<CalisthenicsSkillTree> staticSkillTrees",
        "static final List<CalisthenicsSkillTree> dynamicSkillTrees",
    )
    dynamic_sec = slice_section(
        cal_text,
        "static final List<CalisthenicsSkillTree> dynamicSkillTrees",
        "static List<CalisthenicsPresetWorkout> get basicWorkouts",
    )
    basic_sec = slice_section(
        cal_text,
        "static List<CalisthenicsPresetWorkout> get basicWorkouts",
        "static List<CalisthenicsPresetWorkout> get supplementaryWorkouts",
    )
    supp_sec = slice_section(
        cal_text,
        "static List<CalisthenicsPresetWorkout> get supplementaryWorkouts",
        "get signatureTemplates",
    )

    static_trees = parse_skill_trees(static_sec, "static")
    dynamic_trees = parse_skill_trees(dynamic_sec, "dynamic")
    basic_workouts = parse_presets(basic_sec, "basic")
    supplementary_workouts = parse_presets(supp_sec, "supplementary")

    muscle_counts = Counter(e["muscleGroup"] for e in exercises)
    difficulty_counts = Counter(e["difficulty"] for e in exercises)

    # Validate cross-references
    ex_ids = {e["id"] for e in exercises}
    missing_refs = []
    for tree in static_trees + dynamic_trees:
        for step in tree["steps"]:
            if step["exerciseId"] and step["exerciseId"] not in ex_ids:
                missing_refs.append((tree["id"], step["id"], step["exerciseId"]))

    payload = {
        "schemaVersion": "1.0",
        "sourceNote": (
            "Application exercise catalogue exported reproducibly from "
            "lib/data/exercise_catalog_source.dart and lib/data/calisthenics_catalog.dart. "
            "This is NOT a labelled machine-learning / computer-vision training dataset."
        ),
        "isMlTrainingDataset": False,
        "summary": {
            "totalExercises": len(exercises),
            "staticSkillCount": len(static_trees),
            "dynamicSkillCount": len(dynamic_trees),
            "totalProgressionSteps": sum(t["stepCount"] for t in static_trees + dynamic_trees),
            "basicWorkoutCount": len(basic_workouts),
            "supplementaryWorkoutCount": len(supplementary_workouts),
            "specificImageCount": sum(1 for e in exercises if e["hasSpecificImage"]),
            "muscleGroupCounts": dict(sorted(muscle_counts.items())),
            "difficultyCounts": dict(sorted(difficulty_counts.items())),
            "unresolvedStepExerciseRefs": len(missing_refs),
        },
        "exercises": exercises,
        "staticSkillTrees": static_trees,
        "dynamicSkillTrees": dynamic_trees,
        "basicWorkouts": basic_workouts,
        "supplementaryWorkouts": supplementary_workouts,
    }

    PORTAL_DATA_OUT.parent.mkdir(parents=True, exist_ok=True)
    PORTAL_DATA_OUT.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print(f"Exported {len(exercises)} exercises, {len(static_trees)} static trees, "
          f"{len(dynamic_trees)} dynamic trees, {len(basic_workouts)} basic workouts, "
          f"{len(supplementary_workouts)} supplementary workouts, {len(copied_images)} UI images.")
    if missing_refs:
        print("WARN unresolved step exerciseId refs:", missing_refs[:10])


if __name__ == "__main__":
    main()
