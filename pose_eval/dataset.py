"""Dataset manifest and subject/session-level split leakage validation."""

from __future__ import annotations

import csv
from dataclasses import dataclass, field
from pathlib import Path
from typing import Iterable, Mapping

REQUIRED_MANIFEST_FIELDS: tuple[str, ...] = (
    "sample_id",
    "exercise_id",
    "subject_id",
    "session_id",
    "split",
    "camera_view",
)
VALID_SPLITS: frozenset[str] = frozenset({"train", "val", "test"})


@dataclass(frozen=True)
class DatasetValidationReport:
    """Result of validating manifest integrity and split isolation."""

    record_count: int
    split_counts: dict[str, int]
    errors: tuple[str, ...] = field(default_factory=tuple)

    @property
    def is_valid(self) -> bool:
        return len(self.errors) == 0


def load_manifest_csv(path: str | Path) -> list[dict[str, str]]:
    """Load dataset manifest CSV rows into trimmed string dictionaries."""
    with Path(path).open("r", encoding="utf-8", newline="") as handle:
        reader = csv.DictReader(handle)
        return [
            {str(k).strip(): (v or "").strip() for k, v in row.items() if k is not None}
            for row in reader
        ]


def validate_manifest_records(
    records: Iterable[Mapping[str, str]],
) -> DatasetValidationReport:
    """Check required fields, duplicate IDs, and cross-split subject/session leakage."""
    rows = list(records)
    errors: list[str] = []
    split_counts: dict[str, int] = {split: 0 for split in sorted(VALID_SPLITS)}
    seen_sample_ids: set[str] = set()
    subject_splits: dict[str, set[str]] = {}
    session_splits: dict[str, set[str]] = {}

    if not rows:
        return DatasetValidationReport(
            record_count=0,
            split_counts=split_counts,
            errors=("Manifest is empty",),
        )

    for idx, row in enumerate(rows, start=1):
        missing = [f for f in REQUIRED_MANIFEST_FIELDS if not str(row.get(f, "")).strip()]
        if missing:
            errors.append(f"Row {idx}: missing required fields {missing}")
            continue

        sample_id = row["sample_id"].strip()
        split = row["split"].strip().lower()
        subject_id = row["subject_id"].strip()
        session_id = row["session_id"].strip()

        if sample_id in seen_sample_ids:
            errors.append(f"Duplicate sample_id: {sample_id!r}")
        seen_sample_ids.add(sample_id)

        if split not in VALID_SPLITS:
            errors.append(f"Row {idx} ({sample_id}): invalid split {split!r}")
            continue

        split_counts[split] += 1
        subject_splits.setdefault(subject_id, set()).add(split)
        session_splits.setdefault(session_id, set()).add(split)

    for subject_id, splits in sorted(subject_splits.items()):
        if len(splits) > 1:
            errors.append(
                f"Subject leakage: {subject_id!r} appears across splits {sorted(splits)}"
            )

    for session_id, splits in sorted(session_splits.items()):
        if len(splits) > 1:
            errors.append(
                f"Session leakage: {session_id!r} appears across splits {sorted(splits)}"
            )

    return DatasetValidationReport(
        record_count=len(rows),
        split_counts=split_counts,
        errors=tuple(errors),
    )
