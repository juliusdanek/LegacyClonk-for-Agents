#!/bin/bash
# Builds the game for macOS on Apple silicon from this checkout, with fixed versions as far as macOS allows
# (agent/versions.sh). Usage: agent/build-macos.sh <no-window|window>
# Output: agent/out/stage/<name>/ with the programs and BUILD-INFO.txt. agent/package.sh makes the archive from it.
# Needs the Command Line Tools of Xcode and: brew install llvm@22 ninja
# The script downloads CMake, the C++ library and the prebuilt libraries and checks their SHA-256 sums.
# Not fixed: the exact version of LLVM 22, the version of Ninja, the macOS SDK and the linker. BUILD-INFO.txt names them.
# This script runs with the bash 3.2 of macOS.
# CLONK_TARGET_ARCH=arm64 on an Intel Mac builds the arm64 programs there. They cannot run on that Mac.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

VARIANT="${1:-}"
NAME="$(archive_name "$VARIANT")"
[ "$(uname -s)" = Darwin ] || die "this script is for macOS, use agent/build-linux.sh"
TREE="$OUT/build/$NAME"
STAGE="$OUT/stage/$NAME"

# 1. The compiler. LLVM_PREFIX can name another folder with LLVM of the same major version.
# autobuild/platforms/clang_mac.cmake reads LLVM_PREFIX, NINJA_PREFIX, OSX_SDK, LLVM_CXX_INCLUDE, LLVM_CXX_LIB, LIBCLANG_RT.
LLVM_PREFIX="${LLVM_PREFIX:-$(brew --prefix "llvm@$LLVM_MAJOR")}"
[ -x "$LLVM_PREFIX/bin/clang++" ] || die "no compiler in $LLVM_PREFIX. Run: brew install llvm@$LLVM_MAJOR ninja"
COMPILER="$("$LLVM_PREFIX/bin/clang++" --version | head -n 1)"
case "$COMPILER" in
  *"clang version $LLVM_MAJOR."*) ;;
  *) die "the compiler must be LLVM $LLVM_MAJOR, not: $COMPILER" ;;
esac
command -v ninja >/dev/null || die "ninja is missing. Run: brew install ninja"
NINJA_PREFIX="$(dirname "$(dirname "$(command -v ninja)")")"
OSX_SDK="${OSX_SDK:-/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk}"
[ -d "$OSX_SDK" ] || OSX_SDK="$(xcrun --sdk macosx --show-sdk-path)"
export LLVM_PREFIX NINJA_PREFIX OSX_SDK
# The PNG headers of Mono are found before those of deps/ and do not fit the library.
if [ -d /Library/Frameworks/Mono.framework/Headers ]; then
  echo "warning: /Library/Frameworks/Mono.framework/Headers can break the build. Move the folder away if it does." >&2
fi

# 2. CMake.
CMAKE_DIR="$TOOLS/cmake-$CMAKE_VERSION"
CMAKE="$CMAKE_DIR/CMake.app/Contents/bin/cmake"
if [ ! -x "$CMAKE" ]; then
  fetch "https://github.com/Kitware/CMake/releases/download/v$CMAKE_VERSION/cmake-$CMAKE_VERSION-macos-universal.tar.gz" \
    "$CMAKE_MACOS_SUM"
  rm -rf "$CMAKE_DIR" "$CMAKE_DIR.new" && mkdir -p "$CMAKE_DIR.new"
  tar -xzf "$FETCHED" --strip-components=1 -C "$CMAKE_DIR.new"
  mv "$CMAKE_DIR.new" "$CMAKE_DIR"
fi

# 3. The C++ library, as in autobuild/platforms/Mac.sh. The one of Homebrew is built for the macOS of this machine.
LIBCXX_DIR="$TOOLS/libcxx-$LIBCXX_VERSION"
LLVM_PART="opt/local/libexec/llvm-$LLVM_MAJOR"
if [ ! -d "$LIBCXX_DIR" ]; then
  fetch "$LIBCXX_URL" "$LIBCXX_SUM"
  rm -rf "$LIBCXX_DIR.new" && mkdir -p "$LIBCXX_DIR.new"
  tar -xjf "$FETCHED" -C "$LIBCXX_DIR.new" "./$LLVM_PART/include/c++" "./$LLVM_PART/lib/libc++" \
    "./$LLVM_PART/lib/clang/$LLVM_MAJOR/lib/darwin/libclang_rt.osx.a"
  mv "$LIBCXX_DIR.new" "$LIBCXX_DIR"
fi
export LLVM_CXX_INCLUDE="$LIBCXX_DIR/$LLVM_PART/include/c++/v1"
export LLVM_CXX_LIB="$LIBCXX_DIR/$LLVM_PART/lib/libc++"
export LIBCLANG_RT="$LIBCXX_DIR/$LLVM_PART/lib/clang/$LLVM_MAJOR/lib/darwin/libclang_rt.osx.a"

# 4. The prebuilt libraries.
prepare_deps Mac-aarch64 "$DEPS_MACOS_SUM"

# 5. Configure, build and install into a folder of the build tree. The installed program holds no path of this machine.
# -no_exported_symbols: the program holds its own libc++. Without the flag, macOS connects the C++ symbols
# that the program exports with the libc++ of the system, and the program crashes at the start.
CONSOLE=OFF
[ "$VARIANT" = window ] || CONSOLE=ON
OPTIONS=(-DCMAKE_BUILD_TYPE=RelWithDebInfo "-DCMAKE_OSX_DEPLOYMENT_TARGET=$MACOS_TARGET" -DUSE_LTO=OFF -DUSE_TESTS=OFF
         "-DUSE_CONSOLE=$CONSOLE" "-DCMAKE_EXE_LINKER_FLAGS_RELWITHDEBINFO=-Wl,-no_exported_symbols")
SYSTEM="System: macOS $(sw_vers -productVersion) ($(sw_vers -buildVersion))"
if [ "${CLONK_TARGET_ARCH:-$(uname -m)}" != "$(uname -m)" ]; then
  # CMAKE_SYSTEM_NAME tells CMake that this is a cross-build. Then CMake does not start the test program of
  # cmake/GetArchitecture.cmake, which is for arm64. It takes the result of that program from the three last options.
  OPTIONS+=("-DCMAKE_OSX_ARCHITECTURES=$CLONK_TARGET_ARCH" -DCMAKE_SYSTEM_NAME=Darwin "-DCMAKE_SYSTEM_VERSION=$(uname -r)"
            "-DCMAKE_SYSTEM_PROCESSOR=$CLONK_TARGET_ARCH" -DGET_ARCHITECTURE_RUN_RESULT=0
            -DGET_ARCHITECTURE_RUN_RESULT__TRYRUN_OUTPUT_STDOUT=aarch64 -DGET_ARCHITECTURE_RUN_RESULT__TRYRUN_OUTPUT_STDERR=)
  SYSTEM="$SYSTEM on $(uname -m), runner image ${ImageOS:-none} ${ImageVersion:-}
  Cross-build: made on an Intel host ($(uname -m)) for $CLONK_TARGET_ARCH. The programs were not started on that host."
fi
"$CMAKE" -S "$ROOT" -B "$TREE" -G Ninja -DCMAKE_TOOLCHAIN_FILE="$ROOT/autobuild/platforms/clang_mac.cmake" "${OPTIONS[@]}"
check_spdlog "$TREE"
"$CMAKE" --build "$TREE"
rm -rf "$TREE/inst"
"$CMAKE" --install "$TREE" --prefix "$TREE/inst"

# 6. The programs, signed again after the install step changed them. "-" is an ad-hoc signature: no certificate.
rm -rf "$STAGE" && mkdir -p "$STAGE/licenses/libraries"
if [ "$VARIANT" = window ]; then
  cp -R "$TREE/inst/clonk.app" "$STAGE/"
  codesign --force --sign - "$STAGE/clonk.app"
else
  cp "$TREE/inst/clonk" "$TREE/inst/c4group" "$STAGE/"
  codesign --force --sign - "$STAGE/clonk" "$STAGE/c4group"
fi
cp "$TREE/_deps/spdlog-src/LICENSE" "$STAGE/licenses/libraries/spdlog"
build_info "$NAME" "${OPTIONS[*]}" \
  "$SYSTEM" \
  "Oldest macOS for the program: $MACOS_TARGET" \
  "macOS SDK: $(xcrun --sdk "$OSX_SDK" --show-sdk-version 2>/dev/null || echo unknown)" \
  "Compiler: $COMPILER (Homebrew)" \
  "C++ library: libc++ $LIBCXX_VERSION, legacyclonk/deps $(basename "$(dirname "$LIBCXX_URL")")" \
  "Linker: $(ld -v 2>&1 | head -n 1)" > "$STAGE/BUILD-INFO.txt"
echo "Built: $STAGE"
