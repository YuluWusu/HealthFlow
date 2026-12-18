#!/usr/bin/env python3
"""Generate a high-resolution QR code for the verified deployed HealthFlow portal URL.

Refuses placeholder/unverified URLs so presentation slides never carry a broken QR code.

Usage (requires `qrcode` package, e.g. `pip install qrcode[pil]` or SVG-only `pip install qrcode`):
  python web/portal/scripts/generate_qr.py --url https://<user>.github.io/<repo>/ --out web/portal/public/images/portal-qr.svg
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path
from urllib.parse import urlparse

BLOCKED_HOSTS = {"example.com", "example.org", "your-domain.com", "placeholder.local"}


def validate_url(raw: str) -> str:
    url = raw.strip()
    parsed = urlparse(url)
    if parsed.scheme != "https" or not parsed.netloc:
        raise ValueError("QR URL must be a valid https:// deployed portal URL.")
    host = parsed.hostname or ""
    if host in BLOCKED_HOSTS or "your-" in host or "<" in url or ">" in url:
        raise ValueError(f"Refusing placeholder URL: {url}")
    return url


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate SVG/PNG QR code for the live portal URL.")
    parser.add_argument("--url", required=True, help="Verified live HTTPS URL of the deployed web portal.")
    parser.add_argument("--out", default="web/portal/public/images/portal-qr.svg", help="Output .svg or .png path.")
    args = parser.parse_args()

    try:
        url = validate_url(args.url)
    except ValueError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    try:
        import qrcode
        import qrcode.image.svg
    except ImportError:
        print(
            "Missing Python dependency `qrcode`. Install via:\n"
            "  pip install qrcode\n"
            "Then re-run this script with your verified HTTPS portal URL.",
            file=sys.stderr,
        )
        return 2

    out_path = Path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    if out_path.suffix.lower() == ".svg":
        img = qrcode.make(url, image_factory=qrcode.image.svg.SvgPathImage, box_size=12, border=4)
        img.save(str(out_path))
    else:
        img = qrcode.make(url, box_size=12, border=4)
        img.save(str(out_path))

    print(f"Generated QR code: {out_path} -> {url}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
