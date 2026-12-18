# Findings & Traceable Change Register (`ssiic-2026`)

## 1. Key Codebase & Security Findings (Audited on `ssiic-2026` `5039d2b`)

| Finding ID | Severity | Area | Verified Evidence | Status |
|---|---|---|---|---|
| `F-SEC-01` | Critical | Hardcoded USDA API key | `lib/data/usda_food_service.dart:28` (`ssiic-2026`) contained hardcoded `defaultValue` API key | Fixed on branch `feat/api-proxy-firestore-rules` (`f608b1a`); remains in historical Git commits |
| `F-SEC-02` | Critical | Client-side Gemini API key | `lib/services/remote_coach_service.dart:20,113` (`ssiic-2026`) sent `GEMINI_API_KEY` directly from mobile client; `.env.example.json` carried key placeholder | Fixed on branch `feat/api-proxy-firestore-rules` (`2d8eb40`, `f608b1a`) via Cloudflare Worker proxy |
| `F-SEC-03` | Required | Firestore path scoping | `lib/services/sync_service.dart` (`pushUserProfile`, `pushRecord`, `deleteRecord`, `pullCollection`) used caller-supplied `user.id`/`userId` instead of `fbUser.uid` | Fixed on branch `feat/api-proxy-firestore-rules` (`f608b1a`) |
| `F-SEC-04` | Required | Missing Firestore rules | No `firestore.rules` or emulator unit tests existed on `ssiic-2026` | Added on branch `feat/api-proxy-firestore-rules` (`81b214a`) |
| `F-SEC-05` | Consider | Legacy cross-user/unspecified paths | `lib/data/auth_repository.dart:717` queries `collection('users').where('email', ...)` and `lib/screens/help_support_screen.dart:135` writes `support_feedback` — both denied by default under strict `firestore.rules` | Documented; degrades gracefully via `try/catch` |
| `F-SEC-06` | Consider | Local password hashing & demo login | `lib/models/user.dart` uses single-round SHA-256 salted with email (`hashPassword`); `lib/screens/login_screen.dart:417` pre-fills demo credentials | Out of Task 01 surgical scope; documented for hardening |
| `F-MED-01` | Required | Health KB depth & secondary BYT URLs | Baseline `ssiic-2026` had 10 chunks; `BYT-01`, `BYT-02`, `BYT-06` link to `thuvienphapluat.vn` secondary copies; `5904/QĐ-BYT` shares number with a 2021 COVID-19 decision | Expanded to 46 chunks / 20 sources with explicit verification status on `feat/health-knowledge-citations` (`9765fab`, `5fadce2`) |
| `F-EVD-01` | Required | Missing real-world PPG & ML metrics | `ppg_analyzer_test.dart` is synthetic-only; `front_lever_form.tflite` lacks training/eval artifacts; no SUS survey exists on `ssiic-2026` | Recorded honestly as `SYNTHETIC_TEST` / `NOT_AVAILABLE` |
| `F-ARCH-01` | Consider | God-file screens & nested mini-app | `lib/screens/nutrition_screen.dart` is 6,858 lines (`ssiic-2026`); 7 other screens exceed 1,800 lines; `menu_suggestions/` embeds a standalone Flutter scaffold with 1 Dart file | Documented; not refactored in these scoped PRs |
| `F-GIT-01` | Minor | Unanchored `data/` in `.gitignore` | Commit `593fb51` ignored `data/` globally instead of `/data/`, which also ignored `lib/data/` and `web/portal/public/data/` | Fixed to `/data/` on branch `feat/public-web-portal` (`bad6c97`) |
| `F-DOC-01` | Nit | Stale exercise count comment | `lib/data/exercise_catalog_source.dart` comment mentions "52 động tác", while actual Dart source exports **109** unique `ExerciseItem` entries | Surfaced via reproducible exporter `web/portal/scripts/export_calisthenics_catalog.py` |

## 2. Traceable Git History on `ssiic-2026`

| Commit | Date | Summary | Category |
|---|---|---|---|
| `5039d2b` | `2026-12-11` | Rebuild Smart Meal Planner (12-step wizard, 63 recipes, smart grocery) | Feature / UI |
| `32d7d98` | `2026-12-11` | Merge PR #30 (`fix/health-gemini`) | Integration |
| `ce5a96c` | `2026-12-11` | Integrate Front Lever TFLite 12-feature 5-class form classifier | Model Integration |
| `ebdf58f` | `2026-12-11` | Fix Gemini handling | Bug Fix |
| `bddbac8` | `2026-12-10` | Integrate AI Coach Pose Detection & Bep Xanh menu suggestions | Feature |
| `9dccc33` | `2026-12-10` | Add Bep Xanh menu suggestions Flutter app | Feature |
| `3956b36` | `2026-12-08` | Merge PR #28 (`feature/health-metrics`) | Integration |
| `3499e98` | `2026-12-08` | Add standardized offline assessment and Gemini RAG explanation | Feature / Safety |
| `a72b0ec` | `2026-12-06` | Fix leader photo aspect ratio & simplify version string | UI Fix |
| `09522d8` | `2026-12-05` | Add interactive spotlight tour, AboutAppScreen & founders links | Feature / UI |
| `c76538b` | `2026-12-03` | Calisthenics progressions, HUIT tribute, perf optimization & untrack Firebase configs | Feature / Security |
| `d001689` | `2026-11-28` | Add StepTrackerScreen, fix weight dialog & dark AppBars, update Gemini 3 Flash | Feature / Fix |
| `e04e778` | `2026-11-27` | Direct SQLite `food_items` read/write and offline tombstone queue | Database / Sync |

> Note: Historical commit messages record development history only and are **not** treated as proof that tests pass in the current environment.
