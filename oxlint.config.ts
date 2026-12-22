import cloudflare from "@cloudflare/oxlint-config";
import { defineConfig } from "oxlint";

export default defineConfig({
  extends: [cloudflare],
  env: cloudflare.env,
  ignorePatterns: [
    ...cloudflare.ignorePatterns,
    "kjzz/**/*.html",
    "kjzz/**/*.json",
    "tools/oxlint/**",
    // Vendored changelog tooling from setup-update-changelog: upstream style
    // is exempt from the Cloudflare preset (same as tools/oxlint above).
    "scripts/changelog/**",
    "scripts/bump-version.mjs",
    "scripts/dev.mjs",
  ],
  jsPlugins: [{ name: "dash", specifier: "./tools/oxlint/dash/index.mjs" }],
  rules: {
    "dash/no-unicode-dash": "error",
  },
});
