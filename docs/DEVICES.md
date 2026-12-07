# Physical Device Verification Matrix (`DEVICES.md`)

> Only physical Android devices with reproducible logs/screenshots are recorded here.
> Runtime host for baseline verification: `amphora-build/amphora` (`2026.12-m3.23`, `afd35da0e8a2`, Wine `b9aa9bb979a` GDI RGBA_8888 + `CPU_WRITE_OFTEN`, DXVK `3.1.1-240`, FEX `FEX-2611-79`, zero X11 / zero Khronos Loader).

## 1. Baseline Matrix (2026-12-07, `JimVulkan/mali-panvk v1.6.0` / `58f2c55`, Mesa `27.0.0-devel`)

All devices loaded `libvulkan_panfrost.so` directly via `WINE_ANDROID_VULKAN_HAL` (`HMI`), proving `DT_NEEDED` (`libhardware.so`, `libc++.so`, `libnativewindow.so`, `libsync.so`, `liblog.so`) loads cleanly inside untrusted Android app namespaces on API 36.

| Device | SoC / GPU (Arch) | Android / API | Fossilize Replay (Cross-GPU) | `vk-x64` Offscreen | `vk-x64-window` (AHB WSI) | 64-bit `OpenRA` (DXVK) | 32-bit `Heaven 4.0` (WoW64) | Notes / Precise Defect |
|---|---|---|---|---|---|---|---|---|
| **Samsung Galaxy A35 5G** (`a35x`) | Exynos 1380 / **Mali-G68 MC5** (v9 JM) | Android 16 (API 36) | **PASS** `196/196` (2.8 s) | **PASS** (`16,020 px` exact) | **PASS** `119.9 FPS` (240f, 0 recreates) | **PASS** `68.9 FPS` (HUD `71 FPS`, 31.5°C, screenshot clean) | **FAIL** (`vkMapMemory2EXT -5`) | 64-bit fully working; 32-bit blocked by `kbase` rejecting `MAP_FIXED` on placed map |
| **Samsung Galaxy Tab S10+** (`gts10pwifi`) | Dimensity 9300+ / **Immortalis-G720 MC12** (v12 CSF) | Android 16 (API 36) | **PASS** `196/196` (1.5 s) | **FAIL** (readback all-zero) | **PASS** `121.2 FPS` (240f, 0 recreates) | **PASS** `82.7 FPS` (1,128f, HUD `85.8 FPS`, 29.4°C, screenshot clean) | **FAIL** (`vkMapMemory2EXT -5`) | Zero kernel panic / zero disconnect (unlike `zenithblue v26.3.1`); CSF offscreen CPU readback cache coherency + 32-bit placed map |
| **Google Pixel 9** (`tokay`) | Tensor G4 / **Mali-G715 MC7** (v11 CSF) | Android 16 (API 36) | **PASS** `196/196` (2.2 s) | **FAIL** (readback all-zero) | **PASS** `61.4 FPS` (240f, 0 recreates) | **PASS** `48.5 FPS` (608f, 30.6°C, screenshot clean) | **FAIL** (`vkMapMemory2EXT -5`) | Bypasses previous `v26.3.1` 10 s `vkCreateDevice` timeout; same CSF readback + 32-bit placed map as Tab S10+ |
| **Motorola Edge 40 Neo** (`manaus`) | Dimensity 7030 / **Mali-G610 MC3** (v10 CSF) | Android 14 (API 34) | **FAIL** `0/280` | — | — | — | **FAIL** (`D3D11CreateDevice` failed) | `MESA: kbase: CS_TILER_HEAP_INIT failed (err=25)` (`ENOTTY`: older CSF kbase ioctl struct mismatch) |

## 2. Non-NDK `DT_NEEDED` Compatibility Notes

Verified against `packaging/check-so.sh`:

| Library | Why linked | Observed Android API 34–36 app namespace status |
|---|---|---|
| `libc.so`, `libdl.so`, `libm.so`, `liblog.so`, `libnativewindow.so`, `libsync.so` | Standard Android NDK public libraries | Allowed on all API 31+ devices |
| `libc++.so` | Platform C++ runtime matching `libui.so` gralloc ABI | Loaded cleanly on API 36 (`a35x`, `gts10pwifi`, `tokay`) and API 34 (`manaus`) |
| `libhardware.so` | Android HAL module linkage | Loaded cleanly on API 36 (`a35x`, `gts10pwifi`, `tokay`) and API 34 (`manaus`) |
| `libui.so` | **NOT in `DT_NEEDED`**; opened via `dlopen` at runtime (`IMapper 2.0–5`) with automatic fallback to Arm/MediaTek handle readers when hidden by vendor linker namespace | Safe in restricted app & AdrenoTools namespaces |
| `libandroid.so` | **FORBIDDEN** (hard gate in `packaging/check-so.sh`) | Must remain absent |

## 3. Gate Criteria Before Promoting a Device to Amphora Experimental Whitelist

1. `vk-x64` offscreen pixel readback PASS + upload stress test PASS
2. `vk-x64-window` 240 frames PASS (0 swapchain recreates, 0 visual corruption)
3. Heavy 64-bit DX11 benchmark (FFXIV Dawntrail / GravityMark) **5 consecutive runs**: 0 `device reset`, 0 reboot / FTL infrastructure drop
4. Fast CTS subset PASS on device
5. 32-bit `vk-x86` + 32-bit Unigine Heaven 4.0 DX11 PASS (once dma-buf placed memory lands)
