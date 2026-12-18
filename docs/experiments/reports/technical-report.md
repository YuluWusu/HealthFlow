# HealthFlow — SSIIC 2026 Technical Report (`ssiic-2026`)

## 1. System Overview

HealthFlow (`version: 2.2.0+8` in `pubspec.yaml`, Dart `^3.13.2`, Flutter offline-first architecture) combines SQLite local persistence, optional Firebase Auth / Cloud Firestore synchronization, a Vietnamese/USDA nutrition tracker and Smart Meal Planner, deterministic health rule evaluation with RAG explanation, Calisthenics progressions, camera-based PPG heart-rate estimation, and on-device Pose / Front Lever TFLite form classification.

Codebase footprint verified on `ssiic-2026` (`5039d2b`):
- `181` Dart source files under `lib/`
- `44` test files under `test/` (`446` static `test()` / `testWidgets()` blocks)
- `109` unique Calisthenics exercises, `7` static skill trees, `4` dynamic skill trees (`66` progression steps), `4` basic workouts, `5` supplementary workouts
- `32` deterministic health rules across `7` metrics (`bmi`, `weight`, `blood_pressure`, `blood_glucose`, `heart_rate`, `sleep`, `steps`)

## 2. Work Packages Delivered on Feature Branches (from `ssiic-2026`)

1. **`feat/api-proxy-firestore-rules`** (`2d8eb40`, `f608b1a`, `81b214a`):
   - Adds standalone Cloudflare Worker proxy (`workers/healthflow-api/`) protecting `GEMINI_API_KEY` and `USDA_API_KEY`, verifying Firebase RS256 ID tokens, bounding payloads/queries, caching USDA results (6h), and providing a lightweight `node:22-alpine` Dockerfile.
   - Migrates `RemoteCoachService` and `UsdaFoodService` to `HEALTHFLOW_API_BASE_URL`, removes the hardcoded USDA key, adds LRU cache cap (`100`), fixes `SyncService` to scope Firestore paths by `fbUser.uid`, and cleans `.env.example.json`.
   - Adds `firestore.rules` (strict owner-only access, forbidden credential fields, default deny) and 7-case emulator test suite (`tests/firestore-rules/`).
2. **`feat/health-knowledge-citations`** (`9765fab`, `5fadce2`):
   - Expands `assets/health/health_knowledge.json` from `10` to `46` unique cited entries across all 5 authoritative organizations (`Bộ Y tế`, `WHO`, `ADA`, `AHA`, `CDC`) while keeping `rule_set_version: "1.1-draft"` and all 32 rule thresholds unchanged (`evaluation.strategy = "first_match"`).
   - Adds centralized `assets/health/health_sources.json`, automated validation test `test/health_knowledge_validation_test.dart`, and full source-to-claim audit report `docs/health-knowledge-source-audit.md`.
3. **`feat/public-web-portal`** (`bad6c97`, `f6115e7`, `7523ac7`):
   - Builds responsive HTML/CSS/JS + Bootstrap 5.3 portal inside **`web/portal/`** (leaving both `docs/index.html` and Flutter's `web/index.html` untouched).
   - Reproducibly exports `109` exercises, `11` skill trees (`66` steps), `9` workout presets, and `18` UI images from Dart sources (`web/portal/scripts/export_calisthenics_catalog.py`).
   - Displays synthetic PPG assertion chart, unpublished SUS empty state, accurate Front Lever TFLite spec, disabled APK CTA until real release exists, strict QR script rejecting placeholder URLs, and GitHub Pages workflow.
4. **`docs/experimental-evidence`** (this branch):
   - Consolidates evidence register, methodology, commit-linked findings, limitations, machine-readable CSVs, technical report, and final presentation summary strictly within `ssiic-2026` scope.

## 3. Experimental Evidence Summary

| Domain | Evidence Class | Verified Status |
|---|---|---|
| PPG Analyzer (`lib/utils/ppg_analyzer.dart`) | `SYNTHETIC_TEST` | 12 synthetic test cases specified (7 BPM `±2`, noisy `±3`, HRV pair, 3 rejections); no real camera validation |
| Pose & Front Lever TFLite (`lib/features/pose_vision/`) | `UNIT_TEST` / `NOT_AVAILABLE` | 10 unit tests + `[1,12] -> [1,5]` `14,424`-byte model spec verified; training/accuracy/F1/FPS artifacts absent on `ssiic-2026` |
| Health Rules & RAG (`assets/health/`) | `UNIT_TEST` | 32 deterministic rules preserved; expanded to 46 chunks / 20 sources on Task 02 branch; clinical review required |
| SUS Usability | `NOT_AVAILABLE` | 0 participant responses on `ssiic-2026`; CSV template ready |
| Security & Proxy (`workers/`, `firestore.rules`) | `UNIT_TEST` | Static JSON/brace/secret scans passed; runtime execution pending Node/Firebase/Flutter containers |

## 4. Verification & Reproducibility Commands

Run when Flutter, Node.js, and Firebase Emulator containers are available:

```powershell
# Flutter full verification (inside Flutter container)
flutter pub get
flutter analyze
flutter test

# Cloudflare Worker check & tests (inside minimal node:22-alpine container)
podman build -t localhost/healthflow-api:latest workers/healthflow-api
podman run --rm localhost/healthflow-api:latest

# Firestore rules emulator tests
# See tests/firestore-rules/README.md

# Web portal catalogue export & local preview
python web/portal/scripts/export_calisthenics_catalog.py
python -m http.server 8000 --directory web/portal/public
```

### Actual Verification Counts in This Session (`2026-12-19`)
- **Flutter (`flutter analyze` / `flutter test`):** Not executed (`flutter`/`dart` absent on Windows host; `localhost/ssiic_flutter` absent in `podman-dev`).
- **Worker (`tsc` / `node --test`) & Firestore Emulator:** Not executed (`node`/`firebase` absent on host; no external images pulled due to disk budget).
- **Static checks executed:** Python JSON parsing, Python compile, JS/TS/Dart/rules brace balance, secret scan (`0` leaked hardcoded keys in modified client/worker files), Task 02 schema/reference validation (`46` chunks, `20` sources, `32` rules), Task 03 asset check (`109` exercises, `18` images, `0` unresolved step refs, QR placeholder rejection).
