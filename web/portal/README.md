# HealthFlow Public Web Portal (SSIIC 2026)

Responsive static website built with **HTML + CSS + vanilla JS + Bootstrap 5.3** (zero heavy build toolchain required). Leaves `docs/index.html` and `web/index.html` completely untouched.

## Structure

```text
web/portal/
├── public/
│   ├── index.html
│   ├── styles.css
│   ├── app.js
│   ├── config.js                       # Single APK URL & live portal URL config
│   ├── data/
│   │   ├── calisthenics_catalog.json   # Exported from Dart sources
│   │   └── experiments/
│   │       ├── ppg_metrics.json        # Synthetic regression test assertions only
│   │       ├── pose_spec.json          # Verified Front Lever TFLite & Pose specs
│   │       └── sus_results.json        # Unpublished empty-state schema
│   ├── images/exercise/                # Copied UI illustrations (not ML dataset)
│   └── downloads/README.md
├── scripts/
│   ├── export_calisthenics_catalog.py  # Reproducible Dart -> JSON exporter
│   └── generate_qr.py                  # Refuses placeholder URLs
└── README.md
```

## Regenerate Catalogue Data

```bash
python web/portal/scripts/export_calisthenics_catalog.py
```

Exports:
- **109** unique exercises across 8 muscle groups
- **7** static skill trees + **4** dynamic skill trees (**66** progression steps)
- **4** basic workout presets + **5** supplementary workout presets
- **92** existing UI image assets (`exercise_*.png` + `workout_unified.png`; **86** specific exercise images + fallback)

## Local Preview

```bash
python -m http.server 8000 --directory web/portal/public
```

Open `http://localhost:8000` (uses relative `./data/...` and `./images/...` paths so it works cleanly under any GitHub Pages repository subpath like `https://<user>.github.io/<repo>/`).

## GitHub Pages Deployment

1. In GitHub repository settings → **Pages** → **Source**, select **GitHub Actions**.
2. Workflow `.github/workflows/deploy-web-portal.yml` validates all JSON files and publishes `web/portal/public`.
   - Note: Publishing via GitHub Actions replaces the GitHub Pages root artifact without modifying `docs/index.html` or Flutter's `web/index.html` in Git.
3. **Status:** Not yet deployed in this session — no live URL has been verified.

## Enabling APK Download & Slide QR Code (Automatic on Release)

The workflow `.github/workflows/deploy-web-portal.yml` automatically triggers on `push` to `ssiic-2026`, `release` (`published`, `edited`, `deleted`), and manual `workflow_dispatch`:
1. Generates `web/portal/public/images/portal-qr.svg` from `steps.pages.outputs.base_url` via `generate_qr.py`.
2. Runs `web/portal/scripts/generate_release_config.py` to query the latest published GitHub Release, extract the `.apk` asset URL, version tag, and `sha256` digest (if present), and write `web/portal/public/config.js` into the deployed artifact (no bot commits back to Git).

When no GitHub Release APK exists yet, `apkDownloadUrl` stays `null` and the download button stays disabled.

For manual local QR generation:

```bash
pip install qrcode
python web/portal/scripts/generate_qr.py --url https://<user>.github.io/<repo>/ --out web/portal/public/images/portal-qr.svg
```
