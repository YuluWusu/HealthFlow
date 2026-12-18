# HealthFlow — Summary for SSIIC 2026 Final Presentation

- **Product:** Offline-first Flutter health, nutrition, and Calisthenics companion (`v2.2.0+8`, SQLite-first with optional Firebase sync).
- **Verified Engineering Upgrades (4 separate PR branches from `ssiic-2026`):**
  1. **Backend Security & Cloud Proxy:** Removed client-embedded Gemini & USDA keys via a Cloudflare Worker proxy (`workers/healthflow-api/`) with Firebase RS256 auth, strict input bounds, USDA caching, UID-scoped sync fix, and tested `firestore.rules` (7 emulator cases).
  2. **Traceable Health Knowledge Base:** Expanded from `10` → `46` unique evidence-based chunks backed by `20` sources across `Bộ Y tế`, `WHO`, `ADA`, `AHA`, and `CDC`, preserving all `32` deterministic rules (educational reference, physician review still required).
  3. **Public Bootstrap Web Portal (`web/portal/`):** Reproducibly exports `109` Calisthenics exercises, `11` skill trees (`66` steps), and `9` workout presets; shows honest experimental statuses; ready for GitHub Pages deployment, verified APK URL, and live QR generation.
  4. **Consolidated Evidence Repository (`docs/experiments/`):** Full commit traceability, methodology, CSV datasets, and transparent separation of unit/synthetic tests vs unavailable real-world data.
- **Claims We Explicitly Do NOT Make Until Measured:**
  - No real-world camera PPG accuracy claim (current suite is synthetic regression tests only).
  - No Front Lever TFLite accuracy/F1/FPS claim (training/eval artifacts are not on `ssiic-2026`).
  - No SUS usability score (0 survey responses collected yet).
  - No live APK download link or QR code until deployed/released URLs are verified.
