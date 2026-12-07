# Provenance, Attribution & Patch-Stack Rules (`ORIGIN.md`)

`panvk-bionic` stands on top of Mesa 3D, Collabora's PanVK driver, and community Android `mali_kbase` pioneers. We maintain a **linear, rebaseable commit stack** (never wholesale `git merge` across unrelated Mesa forks) and record the exact origin of every imported change here.

## 1. Upstream & Community Sources

| Source | License | Role in `panvk-bionic` |
|---|---|---|
| **Mesa 3D / Collabora PanVK** (`mesa/mesa`, `27.0.0-devel`) | MIT | Core Vulkan runtime, Panfrost/PanVK compiler, NIR, WSI, `u_gralloc` |
| **`JimVulkan/mali-panvk`** (`58f2c55`, tag `v1.6.0`) | MIT | **Direct baseline** of this repository: `src/panfrost/lib/kmod/kbase_kmod.{c,h}` (JM + CSF), `android/gralloc` (`IMapper 2.0–5` AOSP headers + `mkstubs.py`), `src/panfrost/vulkan/panvk_bc_emu.{c,h}` (`BCn -> ASTC 4x4 / EAC`), and Android Bionic Meson cross-build |
| **`Alhkxsj/mesa`** (2026-12-07) | MIT | Selective cherry-picks only (Phase 1+): MTK/kbase quirk documentation, 411-case Khronos Fast CTS checklist, and measured CSF submit hot-path fixes. *Explicitly NOT importing fork-local KRAID compiler forks, BVH4 RT, or glibc/chroot WSI.* |
| **`zenithblue-oss/panvk-kbase-android`** | MIT | Selective reference / cherry-pick only (Phase 1+): legacy CSF `CS_TILER_HEAP_INIT` uAPI struct fallback (`manaus` / Mali-G610 `ENOTTY`) and 32-bit mapping reference |

## 2. Commit & Licensing Rules

1. **Preserve original copyright & SPDX headers**: Never strip Mesa, Collabora, or JimVulkan copyright headers on derived files. New files authored here carry `SPDX-License-Identifier: MIT`.
2. **Traceable cherry-picks**: Every commit ported from another community fork must include an `Origin: <owner>/<repo>@<sha>` trailer in its commit message and be added to the table below.
3. **Keep shared Mesa files clean**: Put kbase-specific logic under `src/panfrost/lib/kmod/kbase*` or `src/panfrost/vulkan/kbase/`, leaving only minimal dispatch hooks in shared PanVK files. Enforced in CI by `packaging/check-patch-budget.sh`.
4. **Give back upstream**: General bug fixes (e.g. `VK_EXT_map_memory_placed` honesty on kbase, CSF `MEM_SYNC` readback fix, legacy `CS_TILER_HEAP_INIT` fallback) should be contributed back as PRs to `JimVulkan/mali-panvk` once device-verified.

## 3. Patch Stack Ledger (Above `JimVulkan/mali-panvk@58f2c55`)

| # | Commit / Area | Origin | Purpose |
|---|---|---|---|
| 0 | `58f2c55` (11 commits) | `JimVulkan/mali-panvk@58f2c55` | Initial baseline (Mesa `27.0.0-devel`, JM+CSF kbase, `IMapper 2–5` stubs, `panvk_bc_emu`) |
| 1 | `packaging/`, `docs/`, `.github/` | `amphora-build/panvk-bionic` | Phase 0 reproducible build wrapper, `check-so.sh` binary gate, CI workflow, device matrix, origin log |
| 2 | `panvk: disable VK_EXT_map_memory_placed on mali_kbase` | `amphora-build/panvk-bionic` | Phase 0 honesty fix: stop advertising `VK_EXT_map_memory_placed` while `/dev/mali0` rejects `MAP_FIXED` (prevents mid-game `-5` in 32-bit WoW64 until Phase 1 dma-buf placed backing lands) |
