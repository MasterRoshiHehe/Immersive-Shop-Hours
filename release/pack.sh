#!/usr/bin/env bash
# Packs dist/Immersive-Shop-Hours-<version>.zip.
set -euo pipefail
cd "$(dirname "$0")/.."
name="Immersive-Shop-Hours-$(cat release/VERSION)"
out="$PWD/dist/$name"
rm -rf dist
mkdir -p "$out"
(cd release/plugins && sha256sum --check --quiet ../SHA256SUMS)
cp -r release/plugins "$out/plugins"
cp -r scripts README.md CHANGELOG.md LICENSE "$out/"
(cd dist/"$name" && zip -qr "../$name.zip" .)
rm -r "$out"
unzip -l "dist/$name.zip"
