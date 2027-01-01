#!/bin/bash
# Builds the game for Linux x86-64 from this checkout, with fixed versions (agent/versions.sh).
# Usage: agent/build-linux.sh <no-window|window>
# Output: agent/out/stage/<name>/ with the programs and BUILD-INFO.txt. agent/package.sh makes the archive from it.
# Needs the packages of: agent/install-packages-linux.sh build (and window-build for the program with a window).
# The script downloads CMake, GCC and the prebuilt libraries and checks their SHA-256 sums.
# The oldest Linux that the program runs on depends on the C library of the system that builds it.
# The releases come from a build on Ubuntu 22.04.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

VARIANT="${1:-}"
NAME="$(archive_name "$VARIANT")"
[ "$(uname -s)" = Linux ] || die "this script is for Linux, use agent/build-macos.sh"
TREE="$OUT/build/$NAME"
STAGE="$OUT/stage/$NAME"
for tool in curl git zstd ninja ld make perl; do
  command -v "$tool" >/dev/null || die "$tool is missing. Run: agent/install-packages-linux.sh build"
done

# 1. CMake and GCC, each in its own folder. The compiler of the system stays as it is.
CMAKE_DIR="$TOOLS/cmake-$CMAKE_VERSION"
GCC_DIR="$TOOLS/gcc-$GCC_VERSION"
if [ ! -x "$CMAKE_DIR/bin/cmake" ]; then
  fetch "https://github.com/Kitware/CMake/releases/download/v$CMAKE_VERSION/cmake-$CMAKE_VERSION-linux-x86_64.tar.gz" \
    "$CMAKE_LINUX_SUM"
  rm -rf "$CMAKE_DIR" "$CMAKE_DIR.new" && mkdir -p "$CMAKE_DIR.new"
  tar -xzf "$FETCHED" --strip-components=1 -C "$CMAKE_DIR.new"
  mv "$CMAKE_DIR.new" "$CMAKE_DIR"
fi
if [ ! -x "$GCC_DIR/usr/bin/x86_64-linux-gnu-gcc-${GCC_VERSION%%.*}" ]; then
  fetch "https://github.com/legacyclonk/gcc-build/releases/download/$GCC_VERSION/gcc-$GCC_VERSION-x86_64.tar.zst" \
    "$GCC_LINUX_SUM"
  rm -rf "$GCC_DIR" "$GCC_DIR.new" && mkdir -p "$GCC_DIR.new"
  tar -x --zstd -f "$FETCHED" -C "$GCC_DIR.new"
  mv "$GCC_DIR.new" "$GCC_DIR"
fi
export PATH="$GCC_DIR/usr/bin:$CMAKE_DIR/bin:$PATH"
export GCC_ARCH=x86_64 GCC_MAJOR="${GCC_VERSION%%.*}"          # autobuild/platforms/custom_gcc.cmake reads these.

# 2. The prebuilt libraries.
prepare_deps Linux-x64 "$DEPS_LINUX_SUM"

# 3. Configure and build. WITH_DEVELOPER_MODE=OFF: the build with GLib has no CLONK_COMMAND_PIPE.
# USE_X11 is the default of CMakeLists.txt for a window on Linux, and the main loop of the upstream release.
OPTIONS=(-DCMAKE_BUILD_TYPE=RelWithDebInfo -DUSE_LTO=OFF -DUSE_TESTS=OFF -DWITH_DEVELOPER_MODE=OFF)
TARGETS=(clonk)
if [ "$VARIANT" = no-window ]; then
  OPTIONS+=(-DUSE_CONSOLE=ON)
  TARGETS+=(c4group)
else
  # --as-needed: the program asks the system only for the libraries that it uses.
  OPTIONS+=(-DUSE_CONSOLE=OFF -DUSE_X11=ON "-DCMAKE_EXE_LINKER_FLAGS_RELWITHDEBINFO=-Wl,--as-needed")
fi
# CMAKE_SKIP_RPATH: without it, the program would hold the path of deps/lib on the machine that built it.
cmake -S "$ROOT" -B "$TREE" -G Ninja -DCMAKE_TOOLCHAIN_FILE="$ROOT/autobuild/platforms/custom_gcc.cmake" \
  -DCMAKE_SKIP_RPATH=ON "${OPTIONS[@]}"
check_spdlog "$TREE"
cmake --build "$TREE" --target "${TARGETS[@]}"

# 4. The stripped programs. The build ID goes too: it depends on the folder of the build, the rest does not.
rm -rf "$STAGE" && mkdir -p "$STAGE"
for target in "${TARGETS[@]}"; do
  strip --remove-section=.note.gnu.build-id -o "$STAGE/$target" "$TREE/$target"
done
mkdir -p "$STAGE/licenses/libraries"
cp "$TREE/_deps/spdlog-src/LICENSE" "$STAGE/licenses/libraries/spdlog"
build_info "$NAME" "${OPTIONS[*]}" \
  "System: $(. /etc/os-release && echo "$PRETTY_NAME"), $(getconf GNU_LIBC_VERSION)" \
  "Compiler: $("x86_64-linux-gnu-g++-$GCC_MAJOR" --version | head -n 1), legacyclonk/gcc-build $GCC_VERSION" \
  "Linker: $(ld --version | head -n 1)" > "$STAGE/BUILD-INFO.txt"
echo "Built: $STAGE"
