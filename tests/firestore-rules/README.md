# Firestore Security Rules Tests

Runs automated `@firebase/rules-unit-testing` checks against `../../firestore.rules` using the Firebase Emulator Suite.

## Run in a Container (zero host install)

Requires a container with Node.js + Java (for the Firestore emulator), e.g. `node:22-bookworm-slim` + `openjdk-21-jre-headless` + `firebase-tools`:

```powershell
# Example using a disposable container (only downloads when run):
podman run --rm -v "${PWD}:/workspace" -w /workspace/tests/firestore-rules node:22-bookworm-slim `
  sh -c "apt-get update && apt-get install -y --no-install-recommends openjdk-21-jre-headless && npm install --no-audit --no-fund && npx firebase-tools emulators:exec --config firebase.rules-test.json --only firestore 'node --test firestore.rules.test.mjs'"
```

## Run Locally (when Node.js, Java, and `firebase-tools` are installed)

```bash
cd tests/firestore-rules
npm install
npm test
```

## Covered Cases

1. Unauthenticated read/write denied on `users/{uid}` and subcollections.
2. Authenticated owner can read, write, and delete their own `users/{uid}` profile.
3. Cross-user read/write/delete denied on `users/{otherUid}`.
4. Cross-user access denied on subcollections (`health_metrics`, `workout_logs`, `meal_entries`, `meta/settings`).
5. Unsupported paths (`unknown_col`, `meta/other`, `admin/config`, `support_feedback`) denied by default.
6. Forbidden fields (`password_hash`, `gemini_api_key`) and invalid profile field types rejected.
7. Valid owner operations succeed across all 10 supported subcollections.
