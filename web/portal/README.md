# HealthFlow Public Web Portal (SSIIC 2026)

Responsive static website built with **HTML + CSS + vanilla JS + Bootstrap 5.3**. Nutrition uses Node.js 22 to package shared Flutter assets. Leaves `docs/index.html` and `web/index.html` completely untouched.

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
npm ci --ignore-scripts --prefix web/portal
npm run build --prefix web/portal
npm test --prefix web/portal
python -m http.server 8000 --bind 127.0.0.1 --directory web/portal/public
```

Run from the repository root. Open [the portal](http://127.0.0.1:8000/) or [Nutrition](http://127.0.0.1:8000/nutrition/). Rebuild after changing nutrition files or Flutter assets to refresh the offline cache. The generated assets and worker are excluded from Git. Publish the built public directory.

### Nutrition

The journal, water, favorites, meal plan and shopping list use localStorage scoped to this browser and origin. There is no mobile account sync. Reminders run while the page is active. Export the journal and shopping list as CSV before clearing browser data. CSV is a report, not a full backup.

On HTTPS or loopback, a service worker caches about 50 MB including the 30-class TFLite model, barcode reader and Vietnamese/English OCR. Photos are processed in the browser. Confirm guesses, serving sizes and label values before logging. Allergy filters rely on recipe metadata. Savings assume the full quantity of each selected ingredient is available.

Product lookup sends a barcode to Open Food Facts. USDA lookup sends search text to the team proxy. Set the optional GitHub Actions variable or build environment variable `HEALTHFLOW_API_BASE_URL` to the HTTPS origin of the Worker, or enter it in Nutrition settings. Allow the portal origin in the Worker's CORS configuration. The Worker serves `GET /api/v1/usda/foods/search`. Keep USDA credentials exclusively on the server.

## GitHub Pages Deployment

1. In GitHub repository settings → **Pages** → **Source**, select **GitHub Actions**.
2. Workflow `.github/workflows/deploy-web-portal.yml` validates all JSON files and publishes `web/portal/public`.
   - Note: Publishing via GitHub Actions replaces the GitHub Pages root artifact without modifying `docs/index.html` or Flutter's `web/index.html` in Git.
3. **Status:** Not yet deployed in this session — no live URL has been verified.

## Enabling Download Links & Slide QR Code (Automatic on Release)

Mobile binaries are no longer built in GitHub Actions — build locally and attach `.apk` (and optional `.ipa`) directly to the GitHub Release.

The workflow `.github/workflows/deploy-web-portal.yml` automatically triggers on `push` to `ssiic-2026`, `release` (`published`, `edited`, `deleted`), and manual `workflow_dispatch`:
1. Scans the codebase (`export_calisthenics_catalog.py` for exercises/skill trees/images and `npm run build` / `export-nutrition.mjs` for nutrition assets/recipes/model) and validates the generated JSON files.
2. Generates `web/portal/public/images/portal-qr.svg` pointing to `<portal-url>/download.html` via `generate_qr.py` so scanning auto-selects Android (`.apk`) or iOS (`.ipa`).
3. Runs `web/portal/scripts/generate_release_config.py` to query the latest published GitHub Release, extract `.apk`/`.ipa` asset URLs, version tag (falling back to `pubspec.yaml`), and `sha256` digests (if present), and write `web/portal/public/config.js` into the deployed artifact (no bot commits back to Git).

When no GitHub Release APK/IPA exists yet, download buttons stay disabled.

For manual local QR generation:

```bash
pip install qrcode
python web/portal/scripts/generate_qr.py --url https://<user>.github.io/<repo>/ --out web/portal/public/images/portal-qr.svg
```
