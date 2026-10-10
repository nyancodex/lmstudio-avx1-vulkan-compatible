# GPU Vulkan AVX1 — install guide

A drop-in Vulkan backend for LM Studio that works on AVX1-only CPUs. Extract, restart LM Studio, done.

Confirmed working on **LM Studio 0.4.14** (Ivy Bridge + Vulkan-capable GPU).

## What's in the zip

**`llama.cpp-win-x86_64-vulkan-avx1-main-549b9d8.zip`** *(22 MB)* — LM Studio's 2.16.0 Vulkan backend shell with the three core `ggml` DLLs (`ggml-base.dll`, `ggml-cpu.dll`, `ggml-vulkan.dll`) rebuilt from `llama.cpp main` and the manifest patched to advertise AVX1 instead of AVX2.

> An earlier "manifest-only patch" variant has been removed — it failed to load on at least one tester's machine, so this rebuilt version is the only one we ship now.

## Install

1. **Back up your backends folder.** Copy the whole thing somewhere safe:
   ```
   C:\Users\%USERNAME%\.lmstudio\extensions\backends\
   ```

2. **Extract the zip** into that folder. You should end up with a new subfolder:
   ```
   C:\Users\%USERNAME%\.lmstudio\extensions\backends\llama.cpp-win-x86_64-vulkan-avx1-main-549b9d8\
   ```

3. **Fully quit LM Studio** — right-click the system tray icon → *Quit*. Closing the window is not enough.

4. **Reopen LM Studio.** Pick *"Vulkan AVX1 (custom main 549b9d8)"* in the runtime/engine selector.

5. **Load your model.**

## If the model fails to load

LM Studio sometimes picks the wrong runtime when multiple Vulkan backends are installed alongside ours. To force it to use ours:

1. **Back up the whole `backends\` folder** somewhere safe (you did this in step 1 above — good).
2. **Delete everything inside** `C:\Users\%USERNAME%\.lmstudio\extensions\backends\` so it's empty.
3. **Extract our zip again** so it's the only backend present.
4. **Restart LM Studio.** It will now have no choice but to use our backend.

If it still fails after that, the model probably needs newer `llama.cpp` than what we shipped — build your own from [`Generate Backends/`](../../Generate%20Backends/) against the latest source.

## Other troubleshooting

- **Backend doesn't appear in the list** → wrong folder. The path is hidden by default on Windows (`.lmstudio` starts with a dot).
- **LM Studio crashes immediately on load** → the rebuild may be incompatible with your specific LM Studio version. Try restoring your backup and pinning LM Studio to 0.4.14.

## Experimental: LM Studio 2.54.0 backend + AVX1 ggml (MinGW, llama.cpp b11477) — not shipped yet

**`llama.cpp-win-x86_64-vulkan-avx1-2.54.0`** is LM Studio's official Vulkan backend **2.54.0** (bundled with LM Studio **0.4.26-4**, built from llama.cpp release **b11477**, commit [`448147d42`](https://github.com/ggml-org/llama.cpp/commit/448147d42a71d0147c6dc844f99f9ffe7419183a), Oct 7, 2026) with only `ggml-base.dll`, `ggml-cpu.dll` and `ggml-vulkan.dll` replaced. Those three were **cross-compiled on Linux with MinGW-w64 (GCC 14)** from the *same* llama.cpp commit as LM Studio's `llama.dll`, so the ggml enums and function signatures match — see [`Generate Backends/Linux/build_vulkan_avx1_mingw.sh`](../../Generate%20Backends/Linux/build_vulkan_avx1_mingw.sh).

Manifest changes vs. the official one: `"instruction_set_extensions": ["AVX2"]` → `["AVX"]`, `name` → `llama.cpp-win-x86_64-vulkan-avx1-2.54.0`; display name *"Vulkan AVX1 llama.cpp 2.54.0 (b11477, MinGW experimental)"*.

Status: **untested on real hardware**. Notes:

- Use a current LM Studio (0.4.26 or newer) so the `win-llama-vulkan-vendor-v2` package (Vulkan loader) and the 2.54.0 engine layout (`llama-server-impl.dll`) are supported.
- All 328 symbols LM Studio's DLLs import from the ggml DLLs resolve (plain C names only).
- Our ggml DLLs contain no AVX2/FMA/BMI/AVX-512 instructions. LM Studio's own DLLs contain a few dozen AVX2 instructions each, which appear to be MSVC STL runtime-dispatched string/search routines (guarded by a CPU-feature flag); the 2.16.0 DLLs had the same pattern and ran on Ivy Bridge.
- The ggml DLLs link `msvcrt.dll` instead of the UCRT, need no extra runtime DLLs (libgcc/libstdc++/winpthread static), and are built without OpenMP.
- Built with distro `glslc` (shaderc 2025.2), which lacks `GL_EXT_bfloat16`, `GL_EXT_float_e2m1`, `GL_EXT_float_e4m3`, so those Vulkan shader variants are missing.

Keep the `549b9d8` build as a fallback.

## How this was built

LM Studio 2.16.0's stock Vulkan backend folder, with `ggml-base.dll`, `ggml-cpu.dll`, and `ggml-vulkan.dll` replaced by fresh builds from [`ggml-org/llama.cpp`](https://github.com/ggml-org/llama.cpp) commit `549b9d843`:

```
cmake -S . -B build_gpu_vulkan -G Ninja ^
      -DCMAKE_BUILD_TYPE=Release ^
      -DGGML_VULKAN=ON ^
      -DLLAMA_CURL=OFF ^
      -DGGML_NATIVE=OFF ^
      -DGGML_AVX=ON -DGGML_AVX2=OFF -DGGML_FMA=OFF ^
      -DGGML_F16C=ON -DGGML_AVX512=OFF
```

The manifest was patched: `"instruction_set_extensions": ["AVX2"]` → `"AVX"` so LM Studio stops gating it behind AVX2 detection.
