# HealthFlow — Experimental Evidence Repository (SSIIC 2026)

Scope: strictly branch **`ssiic-2026`** (base commit `5039d2b`) plus branch-level summaries for the sibling work packages branched from `ssiic-2026`. External experimental branches (e.g., `pose-estimation`) are explicitly excluded by project scope decision.

## Structure

- [experiment-register.md](experiment-register.md) — traceable inventory of all experiments and evidence classifications.
- [methodology.md](methodology.md) — exact PPG, Pose/Front Lever TFLite, Health Rules/RAG, and SUS methodologies.
- [findings.md](findings.md) — verified code findings, security findings, and commit-linked change register.
- [limitations.md](limitations.md) — honest data, clinical, runtime, and verification gaps.
- `datasets/` — machine-readable CSV records (`ppg_metrics.csv`, `pose_metrics.csv`, `sus_results.csv`).
- `reports/technical-report.md` — full technical report.
- `reports/summary-for-final.md` — concise summary oriented for SSIIC 2026 Final presentation.

## Evidence Integrity Rule

Every record is labelled with one of: `UNIT_TEST`, `SYNTHETIC_TEST`, `BENCHMARK`, `REAL_WORLD_MEASUREMENT`, `USER_SURVEY`, `MODEL_EVALUATION`, or `NOT_AVAILABLE`. Missing measurements remain empty/`N/A` and are never estimated or fabricated.
