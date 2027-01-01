# The fixed versions of the release build. The scripts in this folder read this file.
# To move the fork to a later upstream release, change the values here and in the "container" and "runs-on" lines
# of .github/workflows/agent-release.yml and agent-macos.yml.
# shellcheck shell=bash disable=SC2034  # The scripts that read this file use the variables.

# The upstream release that this branch starts from. The game data comes from the same release.
UPSTREAM_REPOSITORY="legacyclonk/LegacyClonk"
UPSTREAM_TAG="v365"
UPSTREAM_COMMIT="31b2cde5d1d68a86765c68c8252184ca38469c0d"

# CMake, from the releases of Kitware.
CMAKE_VERSION="3.31.6"
CMAKE_LINUX_SUM="5a1133ff103c71eb5120e2cc3de922733e7d8a26a98ae716397e8676adb367bf"
CMAKE_MACOS_SUM="330b9514f5112e5ed4fb08b8b05803b776fd9b539a6ae12927d14dcc0ee2ba8d"

# Linux: the GCC build of the LegacyClonk project.
GCC_VERSION="16.1.0"
GCC_LINUX_SUM="300c02288e25fc9e40b63510c0e882a332dda954adf626263e9785c446b96da2"

# macOS: LLVM from Homebrew. Only the major version is fixed. BUILD-INFO.txt records the exact version.
LLVM_MAJOR="22"
# macOS: the C++ library that goes into the program. It is built for macOS 11, the compiler from Homebrew is not.
LIBCXX_URL="https://github.com/legacyclonk/deps/releases/download/2026-07-07-tools/clang-22-22.1.8_0+analyzer.darwin_20.arm64.tbz2"
LIBCXX_VERSION="22.1.8"
LIBCXX_SUM="aba7ae82b2886c64fd96462acf6d1b2eb364d1e9fa61510b8242bf09ebf1a2a2"
# macOS: the oldest version that the program can run on, as in the upstream build.
MACOS_TARGET="11.3"

# The prebuilt libraries of the LegacyClonk project.
DEPS_VERSION="2026-07-25"
DEPS_LINUX_SUM="fe969c1028fd2ee19bf50866b8d10d3283fabf1e48d9193673f5a73919e3e494"
DEPS_MACOS_SUM="67a62d7e3bef80d46f7dc76d1a9a4425d27a95884f8052fb46c3ba3c329364fa"

# CMakeLists.txt downloads spdlog by its tag. The build stops when the tag is not this commit.
SPDLOG_COMMIT="27cb4c76708608465c413f6d0e6b8d99a4d84302"

# The game data, from the upstream release. Only the smoke tests need it.
CONTENT_ZIP_SUM="254a7bbcc570b19daebb0340b9a2776c4305c5e8e9fc444212d0ebad93c791c4"
GRAPHICS_C4G_SUM="4146962f4201f7ed7b504ae8332dc5c4c3b4303d5fc4aca3ad02c77e4c3fbae3"
SYSTEM_C4G_SUM="d91d9f0c9b56f0ca89ad8810971cbd427ee3391a4f75a841ee58c7aa52c3a478"
