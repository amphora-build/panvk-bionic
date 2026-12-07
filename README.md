# panvk-bionic

Open-source **Mesa 27 PanVK** Vulkan driver for Arm Mali & Immortalis GPUs on **stock, unrooted Android (Bionic / `mali_kbase` `/dev/mali0`)**, maintained by [`amphora-build`](https://github.com/amphora-build).

- **Rootless & stock kernel**: talks directly to Android's vendor `/dev/mali0` (`mali_kbase`, both Job Manager and Command Stream Frontend) without a custom kernel or root.
- **Native Android Bionic**: 16 KB page-aligned `libvulkan_panfrost.so`, exports Android Vulkan HAL (`HMI`) + ICD (`vk_icdGetInstanceProcAddr`), strictly **zero `libandroid.so`** dependency.
- **Built-in gralloc & BCn**: uses `android/gralloc` AOSP headers + generated link stubs (`IMapper 2.0–5` via runtime `dlopen(libui.so)` with Arm/MediaTek handle fallback, zero device blob extraction) and hardware native BC1–BC7 on Valhall/5th-gen (with MIT compute `BCn -> ASTC/EAC` emulation on Bifrost parts lacking hardware decoders).
- **Linear, rebaseable patch stack**: based on [`JimVulkan/mali-panvk`](https://github.com/JimVulkan/mali-panvk) (`58f2c55`, Mesa `27.0.0-devel`), cherry-picking curated MIT fixes from the community with full `Origin:` attribution (see [`docs/ORIGIN.md`](docs/ORIGIN.md)).

## Outputs

Every CI build runs [`packaging/check-so.sh`](packaging/check-so.sh) (ELF64 AArch64, stripped, 16 KB `PT_LOAD`, `HMI` export, `DT_NEEDED` allowlist, zero `RUNPATH`) and produces:

1. `libvulkan_panfrost.so` — stripped Android Vulkan HAL/ICD binary
2. `panvk-bionic-mesa-<ver>-<sha>.zip` — AdrenoTools-compatible package (`meta.json` + `.so` + `NOTICE.txt`)
3. `panvk-bionic-mesa-<ver>-<sha>-addon.tar.xz` — on-demand Amphora Mali experimental addon archive
4. `SHA256SUMS`

## Quick Build (Linux / CI)

Requires Android NDK r29 (API 31+), LLVM 21 (`llvm-21-dev`, `libclang-21-dev`, `clang-21`, `libclc-21-dev`, `libllvmspirvlib-21-dev`), `meson >= 1.5`, `ninja`, `glslangValidator`, and Python 3 (`mako`, `packaging`, `pyyaml`):

```bash
export ANDROID_NDK_HOME=/opt/android-ndk-r29
bash packaging/build.sh
```

## Documentation

- [`docs/DEVICES.md`](docs/DEVICES.md) — physical Android device verification matrix (Firebase Test Lab & local hardware)
- [`docs/ORIGIN.md`](docs/ORIGIN.md) — upstream provenance, license attribution, and patch-stack rules
- [`docs/ROADMAP.md`](docs/ROADMAP.md) — Phase 0 / Phase 1 engineering gates and Amphora integration boundaries

## Status & Warning

**Experimental.** `mali_kbase` is an out-of-tree vendor kernel interface with uAPI differences across SoCs and OEM kernels. This driver is not Khronos Vulkan conformant and is intended for testing and experimental Android workloads (such as Amphora's opt-in Mali addon). See [`docs/DEVICES.md`](docs/DEVICES.md) for verified devices.

## License & Attribution

MIT (inheriting Mesa 3D, Collabora, JimVulkan, and community contributors; see [`android/NOTICE.txt`](android/NOTICE.txt) and [`docs/ORIGIN.md`](docs/ORIGIN.md)).
