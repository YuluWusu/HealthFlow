"""CLI entrypoint for dataset validation and cross-model pose evaluation."""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any, Sequence

from .contract import PoseFrame
from .dataset import load_manifest_csv, validate_manifest_records
from .metrics import ModelEvalSummary, evaluate_model_run
from .report import render_comparison_markdown, write_comparison_csv


def _load_frames_json(path: str | Path) -> list[PoseFrame]:
    payload: Any = json.loads(Path(path).read_text(encoding="utf-8"))
    raw_frames = payload["frames"] if isinstance(payload, dict) else payload
    return [PoseFrame.from_dict(item) for item in raw_frames]


def _load_latency_json(path: str | Path) -> list[float]:
    payload: Any = json.loads(Path(path).read_text(encoding="utf-8"))
    if isinstance(payload, dict):
        return [float(x) for x in payload.get("latency_ms", [])]
    return [float(x) for x in payload]


def _cmd_validate_dataset(args: argparse.Namespace) -> int:
    rows = load_manifest_csv(args.manifest)
    report = validate_manifest_records(rows)
    print(f"Records: {report.record_count} | Splits: {report.split_counts}")
    if not report.is_valid:
        for err in report.errors:
            print(f"ERROR: {err}")
        return 1
    print("Dataset manifest and split isolation: OK")
    return 0


def _cmd_compare(args: argparse.Namespace) -> int:
    gt_frames = _load_frames_json(args.gt)
    summaries: list[ModelEvalSummary] = []

    for spec in args.model:
        parts = spec.split("=", 1)
        if len(parts) != 2:
            raise ValueError(f"Expected --model NAME=PRED_JSON[,LATENCY_JSON], got {spec!r}")
        name, rhs = parts
        pred_path, _, lat_path = rhs.partition(",")
        pred_frames = _load_frames_json(pred_path)
        lat_samples = _load_latency_json(lat_path) if lat_path else None
        summaries.append(
            evaluate_model_run(
                name,
                gt_frames,
                pred_frames,
                min_confidence=args.min_confidence,
                latency_samples_ms=lat_samples,
                warmup_count=args.warmup,
            )
        )

    markdown = render_comparison_markdown(summaries)
    if args.out_md:
        out_md = Path(args.out_md)
        out_md.parent.mkdir(parents=True, exist_ok=True)
        out_md.write_text(markdown, encoding="utf-8")
    if args.out_csv:
        write_comparison_csv(summaries, args.out_csv)
    print(markdown)
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="pose_eval", description="HealthFlow pose evaluation CLI")
    sub = parser.add_subparsers(dest="command", required=True)

    val_p = sub.add_parser("validate-dataset", help="Validate manifest CSV and split isolation")
    val_p.add_argument("--manifest", required=True, help="Path to dataset manifest.csv")
    val_p.set_defaults(func=_cmd_validate_dataset)

    cmp_p = sub.add_parser("compare", help="Evaluate and compare pose prediction JSON files")
    cmp_p.add_argument("--gt", required=True, help="Ground-truth intermediate JSON file")
    cmp_p.add_argument(
        "--model",
        action="append",
        required=True,
        help="Model entry formatted as NAME=PRED_JSON or NAME=PRED_JSON,LATENCY_JSON",
    )
    cmp_p.add_argument("--min-confidence", type=float, default=0.5)
    cmp_p.add_argument("--warmup", type=int, default=10)
    cmp_p.add_argument("--out-md", help="Optional path to save Markdown comparison report")
    cmp_p.add_argument("--out-csv", help="Optional path to save CSV comparison report")
    cmp_p.set_defaults(func=_cmd_compare)
    return parser


def main(argv: Sequence[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    return int(args.func(args))


if __name__ == "__main__":
    raise SystemExit(main())
