#!/usr/bin/env node
import fs from "fs";
import path from "path";
import { fileURLToPath } from "url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "..");

// This repo carries a single package manifest (version ledger). No plugin
// manifest exists here, so sync-version is not installed; the release flow
// only bumps package.json.
export const RELEASE_PACKAGE_FILES = ["package.json"];

const isDirectRun =
  process.argv[1] &&
  path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);

if (isDirectRun) {
  const newVersion = process.argv[2];

  if (!newVersion || !/^\d+\.\d+\.\d+(-[\w.]+)?$/.test(newVersion)) {
    console.error("Usage: node scripts/bump-version.mjs <version>");
    console.error("Example: node scripts/bump-version.mjs 1.5.35");
    console.error("Example: node scripts/bump-version.mjs 1.5.35-beta.1");
    process.exit(1);
  }

  console.log(`Bumping version to ${newVersion}\n`);

  for (const pkgPath of RELEASE_PACKAGE_FILES) {
    const fullPath = path.join(ROOT, pkgPath);
    const pkg = JSON.parse(fs.readFileSync(fullPath, "utf8"));
    const oldVersion = pkg.version;
    pkg.version = newVersion;
    fs.writeFileSync(fullPath, JSON.stringify(pkg, null, 2) + "\n");
    console.log(`  ${pkgPath}: ${oldVersion} -> ${newVersion}`);
  }

  console.log("\nVersion bump complete. Review and commit.");
}
