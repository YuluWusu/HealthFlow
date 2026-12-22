import { bindings, defineConfig } from "cf/config";
import * as entrypoint from "./src/index.ts" with { type: "cf-worker" };

export default defineConfig({
  worker: {
    name: "ssiic-2026",
    entrypoint,
    compatibilityDate: "2026-12-08",
    env: {
      // Non-secret runtime configuration (override per environment as needed).
      FIREBASE_PROJECT_ID: bindings.text("healthflow-39393"),
      ALLOWED_ORIGINS: bindings.text("http://localhost:8080"),
      GEMINI_DEFAULT_MODEL: bindings.text("gemini-3-flash-preview"),
      RATE_LIMIT_GEMINI_PER_MIN: bindings.text("15"),
      RATE_LIMIT_USDA_PER_MIN: bindings.text("30"),

      // Secrets: NEVER put values in this file or commit them to Git.
      GEMINI_API_KEY: bindings.secret(),
      USDA_API_KEY: bindings.secret(),
    },
  },
});
