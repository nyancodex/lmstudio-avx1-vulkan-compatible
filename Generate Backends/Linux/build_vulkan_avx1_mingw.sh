#!/usr/bin/env bash
# Cross-compile ggml-base.dll / ggml-cpu.dll / ggml-vulkan.dll for Windows x86_64
# (AVX1-only CPUs, e.g. Ivy Bridge) on Debian/Ubuntu with MinGW-w64.
# EXPERIMENTAL: the result links against msvcrt.dll instead of MSVC's UCRT.
#
# usage: ./build_vulkan_avx1_mingw.sh [llama.cpp-dir] [work-dir]
#
# IMPORTANT: check out the llama.cpp commit that the target LM Studio backend was built
# from (see its display-data.json release notes, e.g. 2.54.0 = b11477 / 448147d42),
# otherwise the ggml ABI (enums, function signatures) will not match LM Studio's llama.dll.
set -euo pipefail
SRC="${1:-$HOME/llama.cpp}"
X="${2:-$PWD/xbuild}"
BUILD="$SRC/build-mingw"

# sudo apt-get install -y mingw-w64 g++-mingw-w64-x86-64-posix gcc-mingw-w64-x86-64-posix \
#     build-essential cmake ninja-build glslc libvulkan-dev spirv-headers git python3

mkdir -p "$X/sysroot/include" "$X/sysroot/lib"
cp -r /usr/include/vulkan /usr/include/vk_video /usr/include/spirv "$X/sysroot/include/"

# Import library for the Windows Vulkan loader (vulkan-1.dll), generated from the headers.
python3 - "$X" <<'PY'
import re, sys
names = set()
for h in ("vulkan_core.h", "vulkan_win32.h"):
    names |= set(re.findall(r"VKAPI_ATTR\s+\w+\s+VKAPI_CALL\s+(vk\w+)\s*\(", open(f"/usr/include/vulkan/{h}").read()))
open(f"{sys.argv[1]}/vulkan-1.def", "w").write("LIBRARY vulkan-1.dll\nEXPORTS\n" + "\n".join(sorted(names)) + "\n")
PY
x86_64-w64-mingw32-dlltool -d "$X/vulkan-1.def" -l "$X/sysroot/lib/libvulkan-1.a" -D vulkan-1.dll

cat > "$X/mingw-toolchain.cmake" <<TC
set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_PROCESSOR x86_64)
set(CMAKE_C_COMPILER   x86_64-w64-mingw32-gcc-posix)
set(CMAKE_CXX_COMPILER x86_64-w64-mingw32-g++-posix)
set(CMAKE_RC_COMPILER  x86_64-w64-mingw32-windres)
set(CMAKE_FIND_ROOT_PATH /usr/x86_64-w64-mingw32 $X/sysroot)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
TC

# vulkan-shaders-gen is built for the Linux host automatically (llama.cpp detects CMAKE_CROSSCOMPILING).
cmake -S "$SRC" -B "$BUILD" -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$X/mingw-toolchain.cmake" -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_SHARED_LIBS=ON -DGGML_BACKEND_DL=OFF \
  -DGGML_VULKAN=ON -DLLAMA_CURL=OFF -DGGML_NATIVE=OFF \
  -DGGML_AVX=ON -DGGML_AVX2=OFF -DGGML_FMA=OFF -DGGML_F16C=ON -DGGML_AVX512=OFF \
  -DGGML_OPENMP=OFF \
  -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF -DLLAMA_BUILD_SERVER=OFF -DLLAMA_BUILD_TOOLS=OFF \
  -DVulkan_INCLUDE_DIR="$X/sysroot/include" -DVulkan_LIBRARY="$X/sysroot/lib/libvulkan-1.a" \
  -DVulkan_GLSLC_EXECUTABLE="$(command -v glslc)" \
  -DSPIRV-Headers_DIR=/usr/share/cmake/SPIRV-Headers \
  "-DCMAKE_SHARED_LINKER_FLAGS=-static-libgcc -static-libstdc++ -static -s -Wl,--exclude-libs,ALL"

cmake --build "$BUILD" --target ggml-base ggml-cpu ggml-vulkan -j"$(nproc)"
ls -la "$BUILD"/bin/ggml-*.dll
