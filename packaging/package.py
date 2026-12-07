#!/usr/bin/env python3
"""Package stripped libvulkan_panfrost.so as an AdrenoTools-compatible zip for panvk-bionic.

Usage: packaging/package.py <stripped libvulkan_panfrost.so> <output dir> <tag>
"""
import json
import os
import re
import subprocess
import sys
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def git(*args):
    try:
        return subprocess.run(
            ["git", "-C", ROOT, *args], capture_output=True, text=True, check=True
        ).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        return ""


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    lib, out_dir, tag = sys.argv[1], sys.argv[2], sys.argv[3]

    mesa_version = open(os.path.join(ROOT, "VERSION")).read().strip()
    header = open(os.path.join(ROOT, "include", "vulkan", "vulkan_core.h")).read()
    patch = re.search(r"#define VK_HEADER_VERSION (\d+)", header)
    vulkan = f"Vulkan 1.4.{patch.group(1)}" if patch else "Vulkan 1.4"
    count = git("rev-list", "--count", "HEAD") or "1"

    meta = {
        "schemaVersion": 1,
        "name": f"PanVK Bionic ({tag})",
        "description": (
            f"Open-source Mesa {mesa_version} PanVK Vulkan driver for Arm Mali GPUs on stock "
            "Android mali_kbase (Bionic, rootless). Built on JimVulkan/mali-panvk with curated "
            "community kbase fixes."
        ),
        "author": "amphora-build (based on Mesa / Collabora / JimVulkan)",
        "packageVersion": count,
        "vendor": "Mesa",
        "driverVersion": vulkan,
        "minApi": 31,
        "libraryName": "libvulkan_panfrost.so",
    }

    os.makedirs(out_dir, exist_ok=True)
    zip_path = os.path.join(out_dir, f"{tag}.zip")
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("meta.json", json.dumps(meta, indent=2) + "\n")
        z.write(lib, "libvulkan_panfrost.so")
        z.write(os.path.join(ROOT, "android", "NOTICE.txt"), "NOTICE.txt")
    print(f"packaged {zip_path} ({vulkan}, {os.path.getsize(zip_path) / 1e6:.1f} MB)")


if __name__ == "__main__":
    main()
