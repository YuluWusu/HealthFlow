# Experimental Datasets (`ssiic-2026`)

- `ppg_metrics.csv` — Assertion specification rows extracted directly from `test/ppg_analyzer_test.dart` (`SYNTHETIC_TEST`). `observed_bpm` is intentionally blank because the Flutter test suite was not executed in this environment.
- `pose_metrics.csv` — Static specification & unit-test inventory from `lib/features/pose_vision/` and `test/pose_analyzer_test.dart` (`UNIT_TEST` / `NOT_AVAILABLE`). Training and inference FPS fields are intentionally blank.
- `sus_results.csv` — Empty anonymized input template ready for real SUS survey collection (`NOT_AVAILABLE`). Do not commit participant PII (names, emails, phone numbers, or personal health measurements).
