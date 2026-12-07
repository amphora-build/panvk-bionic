#!/usr/bin/env bash
# Single entrypoint for building, verifying, and packaging panvk-bionic for Android arm64 (API 31+).
#
# Usage:
#   packaging/build.sh [path-to-android-ndk]
#
# Environment overrides:
#   ANDROID_NDK_HOME / ANDROID_NDK_ROOT  Android NDK path (r29 tested)
#   BUILD_DIR                            Android cross-build dir (default: build-android)
#   OUT_DIR                              Output directory (default: dist)
#   GRALLOC                              1 (default, libui IMapper 2-5 + handle fallback) or 0
#   SKIP_HOST_TOOLS                      1 to reuse prebuilt mesa_clc/vtn_bindgen2/panfrost_compile on PATH
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

NDK="${1:-${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-}}}"
if [ -z "$NDK" ] || [ ! -d "$NDK" ]; then
    echo "error: pass Android NDK path or set ANDROID_NDK_HOME" >&2
    exit 1
fi

OUT_DIR="${OUT_DIR:-$ROOT/dist}"
BUILD_DIR="${BUILD_DIR:-build-android}"

# Delegate core two-stage Mesa build to upstream-derived build.sh.
BUILD_DIR="$BUILD_DIR" "$ROOT/build.sh" "$NDK"

SO="$ROOT/$BUILD_DIR/libvulkan_panfrost.so"
if [ ! -f "$SO" ]; then
    echo "error: expected stripped driver at $SO" >&2
    exit 1
fi

# Meson leaves build-tree RUNPATH ($ORIGIN/../../android_stub) on uninstalled build targets.
if command -v patchelf >/dev/null 2>&1; then
    patchelf --remove-rpath "$SO"
fi

# Enforce Phase 0 binary hygiene gate before packaging.
"$ROOT/packaging/check-so.sh" "$SO"

mkdir -p "$OUT_DIR"
VERSION="$(tr -d '\r\n' < "$ROOT/VERSION")"
SHORT_SHA="$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo unknown)"
TAG="panvk-bionic-mesa-${VERSION}-${SHORT_SHA}"

# 1. Raw HAL binary
cp -f "$SO" "$OUT_DIR/libvulkan_panfrost.so"

# 2. AdrenoTools-compatible zip (produced by android/package.py into dist/)
python3 "$ROOT/packaging/package.py" "$SO" "$OUT_DIR" "$TAG"

# 3. Amphora on-demand Addon archive (.tar.xz + manifest json)
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/lib"
cp -f "$SO" "$STAGE/lib/libvulkan_panfrost.so"
cp -f "$ROOT/android/NOTICE.txt" "$STAGE/NOTICE.txt"
ADDON_TAR="$OUT_DIR/${TAG}-addon.tar.xz"
tar -C "$STAGE" --sort=name --mtime='UTC 2026-01-01' --owner=0 --group=0 --numeric-owner \
    -cJf "$ADDON_TAR" lib/libvulkan_panfrost.so NOTICE.txt

# 4. Unified SHA256SUMS
(
    cd "$OUT_DIR"
    shasum -a 256 libvulkan_panfrost.so "${TAG}.zip" "${TAG}-addon.tar.xz" > SHA256SUMS 2>/dev/null || \
        sha256sum libvulkan_panfrost.so "${TAG}.zip" "${TAG}-addon.tar.xz" > SHA256SUMS
)

echo "==> Artifacts ready in $OUT_DIR:"
cat "$OUT_DIR/SHA256SUMS"
