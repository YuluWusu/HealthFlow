"""Markdown and CSV comparison report writers for evaluated pose models."""

from __future__ import annotations

import csv
from pathlib import Path
from typing import Sequence

from .metrics import ModelEvalSummary

CSV_COLUMNS: tuple[str, ...] = (
    "model_name",
    "frame_count",
    "pose_detection_rate",
    "keypoint_recall",
    "mean_oks",
    "pck_0_05",
    "pck_0_10",
    "pck_0_20",
    "mean_jitter",
    "flicker_rate",
    "latency_mean_ms",
    "latency_median_ms",
    "latency_p95_ms",
    "fps",
)


def _summary_row(summary: ModelEvalSummary) -> dict[str, object]:
    return {
        "model_name": summary.model_name,
        "frame_count": summary.frame_count,
        "pose_detection_rate": round(summary.pose_detection_rate, 4),
        "keypoint_recall": round(summary.keypoint_recall, 4),
        "mean_oks": round(summary.mean_oks, 4),
        "pck_0_05": round(summary.pck_by_threshold.get(0.05, 0.0), 4),
        "pck_0_10": round(summary.pck_by_threshold.get(0.10, 0.0), 4),
        "pck_0_20": round(summary.pck_by_threshold.get(0.20, 0.0), 4),
        "mean_jitter": round(summary.jitter.mean_jitter, 5) if summary.jitter else "",
        "flicker_rate": round(summary.jitter.flicker_rate, 4) if summary.jitter else "",
        "latency_mean_ms": round(summary.latency.mean_ms, 2) if summary.latency else "",
        "latency_median_ms": round(summary.latency.median_ms, 2) if summary.latency else "",
        "latency_p95_ms": round(summary.latency.p95_ms, 2) if summary.latency else "",
        "fps": round(summary.latency.fps, 2) if summary.latency else "",
    }


def write_comparison_csv(summaries: Sequence[ModelEvalSummary], path: str | Path) -> Path:
    """Write model comparison summary rows to CSV."""
    target = Path(path)
    target.parent.mkdir(parents=True, exist_ok=True)
    with target.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=CSV_COLUMNS)
        writer.writeheader()
        for summary in summaries:
            writer.writerow(_summary_row(summary))
    return target


def _fmt_optional(value: object) -> object:
    return "-" if value == "" else value


def render_comparison_markdown(summaries: Sequence[ModelEvalSummary]) -> str:
    """Render a cross-model comparison table in Markdown."""
    lines = [
        "# Pose Model Comparison Report",
        "",
        "| Model | Frames | Pose Det | KP Recall | Mean OKS | PCK@0.05 | PCK@0.10 | PCK@0.20 | Jitter | Flicker | Median (ms) | P95 (ms) | FPS |",
        "|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|",
    ]
    for s in summaries:
        row = _summary_row(s)
        lines.append(
            f"| {row['model_name']} | {row['frame_count']} | {row['pose_detection_rate']} "
            f"| {row['keypoint_recall']} | {row['mean_oks']} | {row['pck_0_05']} "
            f"| {row['pck_0_10']} | {row['pck_0_20']} | {_fmt_optional(row['mean_jitter'])} "
            f"| {_fmt_optional(row['flicker_rate'])} | {_fmt_optional(row['latency_median_ms'])} "
            f"| {_fmt_optional(row['latency_p95_ms'])} | {_fmt_optional(row['fps'])} |"
        )
    return "\n".join(lines) + "\n"
