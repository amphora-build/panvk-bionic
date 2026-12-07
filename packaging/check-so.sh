#!/usr/bin/env bash
# Binary hygiene gate for panvk-bionic Android Vulkan HAL (libvulkan_panfrost.so).
#
# Verifies:
#   1. ELF64 little-endian AArch64 shared object, stripped (.symtab / .debug* absent)
#   2. Every PT_LOAD segment has alignment >= 0x4000 (Android 16 KB page safety)
#   3. Required HAL/ICD entry symbols exported: HMI, vk_icdGetInstanceProcAddr
#   4. Zero RPATH / RUNPATH
#   5. DT_NEEDED strictly within the documented allowlist (and NEVER libandroid.so)
set -euo pipefail

if [ $# -ne 1 ]; then
    echo "usage: $0 <path-to-libvulkan_panfrost.so>" >&2
    exit 2
fi

SO="$1"
if [ ! -f "$SO" ]; then
    echo "error: file not found: $SO" >&2
    exit 1
fi

find_tool() {
    local name="$1"
    if command -v "$name" >/dev/null 2>&1; then
        command -v "$name"
        return 0
    fi
    for dir in \
        "${ANDROID_NDK_HOME:-}/toolchains/llvm/prebuilt"/*/bin \
        "${ANDROID_NDK_ROOT:-}/toolchains/llvm/prebuilt"/*/bin \
        "$HOME/Library/Android/sdk/ndk"/*/toolchains/llvm/prebuilt/*/bin \
        "$HOME/Android/Sdk/ndk"/*/toolchains/llvm/prebuilt/*/bin \
        /opt/homebrew/opt/llvm/bin; do
        if [ -x "$dir/$name" ]; then
            printf '%s\n' "$dir/$name"
            return 0
        fi
    done
    return 1
}

READELF="$(find_tool llvm-readelf || find_tool readelf || true)"
NM="$(find_tool llvm-nm || find_tool nm || true)"
if [ -z "$READELF" ] || [ -z "$NM" ]; then
    echo "error: need llvm-readelf/readelf and llvm-nm/nm on PATH or in Android NDK" >&2
    exit 1
fi

FAIL=0

# 1. Architecture & stripped check
HDR="$("$READELF" -h "$SO")"
if ! printf '%s\n' "$HDR" | grep -q "ELF64"; then
    echo "FAIL: not ELF64" >&2
    FAIL=1
fi
if ! printf '%s\n' "$HDR" | grep -qi "AArch64"; then
    echo "FAIL: not AArch64" >&2
    FAIL=1
fi
SECS="$("$READELF" -S "$SO")"
if printf '%s\n' "$SECS" | grep -qE '[[:space:]](\.symtab|\.debug_)'; then
    echo "FAIL: unstripped (.symtab or .debug_* section present)" >&2
    FAIL=1
fi

# 2. 16 KB (0x4000) PT_LOAD alignment check
while IFS= read -r align; do
    [ -z "$align" ] && continue
    val=$((align))
    if [ "$val" -lt 16384 ]; then
        echo "FAIL: PT_LOAD alignment $align (< 0x4000 / 16 KB)" >&2
        FAIL=1
    fi
done < <("$READELF" -l "$SO" | awk '$1 == "LOAD" { print $NF }')

# 3. Required exported HAL + ICD symbols
DYNSYMS="$("$NM" -D --defined-only "$SO")"
for sym in HMI vk_icdGetInstanceProcAddr; do
    if ! printf '%s\n' "$DYNSYMS" | awk '{print $NF}' | grep -qx "$sym"; then
        echo "FAIL: missing required exported symbol: $sym" >&2
        FAIL=1
    fi
done

# 4. Forbidden RPATH / RUNPATH
DYN="$("$READELF" -d "$SO")"
if printf '%s\n' "$DYN" | grep -qE '\((RPATH|RUNPATH)\)'; then
    echo "FAIL: RPATH or RUNPATH present" >&2
    FAIL=1
fi

# 5. DT_NEEDED strict allowlist (never libandroid.so!)
# Non-NDK entries documented in docs/ORIGIN.md & docs/DEVICES.md:
#   - libc++.so       : platform C++ runtime required by libui gralloc ABI (present on API 31+)
#   - libhardware.so  : Android HAL header link (verified loadable in API 34-36 app namespace on A35/S10+/Pixel 9)
ALLOWED_NEEDED='^(libc\.so|libdl\.so|libm\.so|liblog\.so|libnativewindow\.so|libsync\.so|libc\+\+\.so|libhardware\.so)$'
NEEDED_LIST="$(printf '%s\n' "$DYN" | sed -n 's/.*(NEEDED).*Shared library: \[\(.*\)\].*/\1/p')"
while IFS= read -r lib; do
    [ -z "$lib" ] && continue
    if [ "$lib" = "libandroid.so" ]; then
        echo "FAIL: forbidden DT_NEEDED libandroid.so (breaks Wine/Bionic isolation)" >&2
        FAIL=1
    elif ! printf '%s\n' "$lib" | grep -qE "$ALLOWED_NEEDED"; then
        echo "FAIL: unexpected DT_NEEDED library not in allowlist: $lib" >&2
        FAIL=1
    fi
done <<< "$NEEDED_LIST"

SIZE="$(wc -c < "$SO" | tr -d ' ')"
SHA="$( (shasum -a 256 "$SO" 2>/dev/null || sha256sum "$SO") | awk '{print $1}' )"
echo "check-so: $SO ($SIZE B, sha256=$SHA)"
echo "check-so: DT_NEEDED: $(printf '%s' "$NEEDED_LIST" | tr '\n' ' ')"

if [ "$FAIL" -ne 0 ]; then
    echo "check-so: FAILED" >&2
    exit 1
fi
echo "check-so: PASS"
