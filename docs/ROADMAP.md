# Engineering Roadmap (`ROADMAP.md`)

## Phase 0 — Reproducible Baseline & Hygiene Gates (Current)

Goal: Reproduce `JimVulkan/mali-panvk v1.6.0` cleanly from our own CI with binary hygiene enforcement and honest 32-bit capability reporting.

- [x] Clone `JimVulkan/mali-panvk@58f2c55` baseline into `amphora-build/panvk-bionic`
- [x] Add `packaging/build.sh`, `packaging/check-so.sh`, `packaging/package.py`, `packaging/check-patch-budget.sh`
- [x] Add `.github/workflows/build.yml` and driver-only bug issue template
- [x] Document initial 4-device Mali FTL matrix (`docs/DEVICES.md`) and provenance (`docs/ORIGIN.md`)
- [x] Disable false `VK_EXT_map_memory_placed` advertisement on `mali_kbase`
- [ ] Run first CI build on `ubuntu-24.04` and verify `packaging/check-so.sh` PASS
- [ ] Re-verify CI binary on FTL (`a35x`, `gts10pwifi`, `tokay`): Fossilize `196/196`, `vk-x64-window` PASS, OpenRA FPS within ±10% of `v1.6.0`

## Phase 1 — P0 Correctness, Heavy 64-bit Gate & Amphora Addon

Order matters: **fix BO cache coherency first**, because 32-bit mapped memory also relies on explicit CPU/GPU cache synchronization.

### P0-1: CSF Offscreen CPU Readback & BO Cache Sync (`gts10pwifi`, `tokay`)
- Root-cause hypothesis (verified in `src/panfrost/lib/kmod/kbase_kmod.c`): `kbase_kmod` sets `PAN_KMOD_BO_FLAG_WB_MMAP` (`BASE_MEM_CACHED_CPU`) on non-coherent CSF SoCs (`coherency = none`), without calling `KBASE_IOCTL_MEM_SYNC`.
- Discriminating test: confirm via `KBASE_IOCTL_MEM_SYNC` vs uncached mapping; fix readback and add an upload-direction coherency stress test.
- Gate: `vk-x64` offscreen pixel verification PASS on `a35x`, `gts10pwifi`, and `tokay`.

### P0-2: 32-bit WoW64 Placed Memory via dma-buf Backing
- Keep `VK_EXT_map_memory_placed` semantics intact for Wine `win32u` without touching 64-bit paths: when an app enables `memoryMapPlaced` (WoW64 only), back host-visible memory allocations with dma-buf (`AHardwareBuffer` BLOB) → GPU uses existing dma-buf import, CPU uses `MAP_FIXED` + `DMA_BUF_IOCTL_SYNC` on the dma-buf fd (never `MAP_FIXED` on `/dev/mali0`).
- Cross-check how `zenithblue-oss` passed `vk-x86` on `manaus` before committing to implementation details.
- Gate: `vk-x86` PASS and 32-bit Unigine Heaven 4.0 DX11 completes cleanly on `a35x`, `gts10pwifi`, `tokay`.

### P1-1: Heavy 64-bit Stability & Fast CTS Gate
- Run a heavy 64-bit DX11 load (FFXIV Dawntrail Benchmark / GravityMark) **5 consecutive runs** per device: 0 `device reset`, 0 reboot / FTL infrastructure drop.
- Port `Alhkxsj/mesa`'s 411-case Khronos Fast CTS list + minimal HAL-to-ICD shim for on-device dEQP validation.

### P1-2: Legacy CSF uAPI Fallback (`manaus` / Mali-G610)
- Add version-negotiated `CS_TILER_HEAP_INIT` ioctl struct fallback (time-boxed to one iteration; drop `manaus` from whitelist if blocked by deeper kernel defects).

### P1-3: Amphora Experimental Addon Integration
- Revise Amphora D4 (Mali = experimental opt-in addon only, not in default 82 MB runtime, no driver switch UI, no system-driver fallback).
- Add nullable `panvk: AddonArtifact?` to `recipe.json` (reusing `mono` download/SHA-256 pipeline), deterministic GPU-whitelist routing, and a **reboot guard sentinel file** (auto-disables addon if previous session died via kernel reboot).
- Gate: Lenovo Y700 Adreno 830 `smoke.sh full` 41/41 unchanged.
