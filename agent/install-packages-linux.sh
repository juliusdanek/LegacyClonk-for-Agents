#!/bin/bash
# Installs packages on Ubuntu or Debian. Usage: agent/install-packages-linux.sh <list ...>
# Lists:
#   build         to build the program without a window
#   window-build  also needed to build the program with a window
#   window-run    the system libraries that the program with a window needs to run
#   test          also needed for the smoke tests
set -euo pipefail

packages=()
[ $# -gt 0 ] || set -- help
for list in "$@"; do
  case "$list" in
    build) packages+=(ca-certificates curl git zstd ninja-build binutils libc6-dev make perl file
                      libmpc3 libmpfr6 libgmp10 libisl23 libzstd1 zlib1g) ;;
    # libxext-dev: FindX11.cmake stops without it. libsm-dev and libice-dev: the prebuilt GLEW names these libraries.
    window-build) packages+=(pkg-config libgl-dev libopengl-dev libglu1-mesa-dev libglib2.0-dev
                             libx11-dev libxext-dev libxpm-dev libxxf86vm-dev libsm-dev libice-dev) ;;
    window-run) packages+=(libopengl0 libglx0 libglu1-mesa libx11-6 libxpm4 libxxf86vm1 libglib2.0-0 libgl1-mesa-dri) ;;
    test) packages+=(ca-certificates curl unzip binutils file xvfb xauth) ;;
    *) sed -n '2,7s/^# //p' "$0" >&2; exit 2 ;;
  esac
done
as_root=()
[ "$(id -u)" = 0 ] || as_root=(sudo)
"${as_root[@]}" apt-get update -q
"${as_root[@]}" env DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends "${packages[@]}"
