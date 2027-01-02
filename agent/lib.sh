# Shared functions of the scripts in this folder. Use it with: . "$(dirname "$0")/lib.sh"
# shellcheck shell=bash disable=SC2034  # The scripts that read this file use the variables.

AGENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$AGENT_DIR")"
. "$AGENT_DIR/versions.sh"

OUT="${CLONK_BUILD_OUT:-$AGENT_DIR/out}"                     # Everything that the scripts make, apart from deps/.
TOOLS="${CLONK_TOOLCHAIN_DIR:-$OUT/toolchain}"               # Compiler and CMake. Another build can share this folder.
DOWNLOADS="$OUT/downloads"

ALL_NAMES=(LegacyClonk-agent-linux-x86_64-no-window LegacyClonk-agent-linux-x86_64-window
           LegacyClonk-agent-macos-arm64-no-window LegacyClonk-agent-macos-arm64-window)

die() { echo "error: $*" >&2; exit 1; }

# sha256 <file ...>: the sums in the format of sha256sum. Not every macOS has sha256sum.
sha256() { if command -v sha256sum >/dev/null; then sha256sum "$@"; else shasum -a 256 "$@"; fi; }

# check_sum <file> <sum>
check_sum() { [ "$(sha256 "$1" | cut -d' ' -f1)" = "$2" ]; }

# fetch <url> <sum>: downloads a file into $DOWNLOADS and checks it. Sets FETCHED to its path.
# A file from an earlier run is used again when its sum is right.
fetch() {
  FETCHED="$DOWNLOADS/$(basename "$1")"
  mkdir -p "$DOWNLOADS"
  if [ -f "$FETCHED" ] && check_sum "$FETCHED" "$2"; then return; fi
  echo "Download: $1"
  curl -fsSL --retry 3 -o "$FETCHED.part" "$1"
  check_sum "$FETCHED.part" "$2" || die "$1 does not have the SHA-256 sum $2."
  mv -f "$FETCHED.part" "$FETCHED"
}

# archive_name <window|no-window>: the name of the release file for this system, without its ending.
# CLONK_TARGET_ARCH=arm64 on an Intel Mac: the name of the arm64 file that agent/build-macos.sh builds there.
archive_name() {
  case "$1" in window|no-window) ;; *) die "the variant must be window or no-window, not '$1'" ;; esac
  case "$(uname -s)-${CLONK_TARGET_ARCH:-$(uname -m)}" in
    Linux-x86_64) echo "LegacyClonk-agent-linux-x86_64-$1" ;;
    Darwin-arm64) echo "LegacyClonk-agent-macos-arm64-$1" ;;
    *) die "these scripts build for Linux x86-64 and for macOS arm64 only, not for $(uname -s) ${CLONK_TARGET_ARCH:-$(uname -m)}" ;;
  esac
}

# prepare_deps <Linux-x64|Mac-aarch64> <sum>: unpacks the prebuilt libraries into deps/, where CMakeLists.txt expects them.
prepare_deps() {
  local stamp="$ROOT/deps/.agent-build"
  if [ "$(cat "$stamp" 2>/dev/null)" = "$2 $ROOT" ]; then return; fi
  if [ -e "$ROOT/deps" ] && [ ! -f "$stamp" ]; then
    die "$ROOT/deps exists and is not from this script. Move it away, then start again."
  fi
  fetch "https://github.com/legacyclonk/deps/releases/download/$DEPS_VERSION/lc_deps-$1.tar.gz" "$2"
  rm -rf "$ROOT/deps"
  mkdir "$ROOT/deps"
  tar -xzf "$FETCHED" -C "$ROOT/deps"
  (cd "$ROOT/deps" && ./fix_paths.sh)
  echo "$2 $ROOT" > "$stamp"
}

# check_spdlog <build tree>: the one library that CMake downloads itself.
check_spdlog() {
  [ "$(git -C "$1/_deps/spdlog-src" rev-parse HEAD)" = "$SPDLOG_COMMIT" ] \
    || die "the spdlog source in $1 is not the commit $SPDLOG_COMMIT"
}

# build_info <name> <build options> <one line for each tool ...>: writes what a program was built from.
build_info() {
  local name="$1" options="$2" commit
  shift 2
  commit="$(git -C "$ROOT" rev-parse HEAD)"
  if [ -n "$(git -C "$ROOT" status --porcelain --untracked-files=no)" ]; then commit="$commit, with local changes"; fi
  echo "$name"
  echo
  echo "Source"
  echo "  Fork commit: $commit"
  if [ -n "${GITHUB_REPOSITORY:-}" ]; then
    echo "  Fork: ${GITHUB_SERVER_URL:-https://github.com}/$GITHUB_REPOSITORY"
  fi
  echo "  Based on: $UPSTREAM_REPOSITORY $UPSTREAM_TAG, commit $UPSTREAM_COMMIT"
  echo
  echo "Build"
  printf '  %s\n' "$@"
  echo "  CMake: $CMAKE_VERSION"
  echo "  Ninja: $(ninja --version)"
  echo "  Options: $options"
  echo
  echo "Libraries inside the program"
  echo "  legacyclonk/deps $DEPS_VERSION:"
  awk -F': *' 'FNR == 1 { name = "" }  $1 == "Name" { name = $2 }  $1 == "Version" { print "    " name " " $2 }' \
    "$ROOT"/deps/lib/pkgconfig/*.pc | sort -u
  echo "  spdlog, commit $SPDLOG_COMMIT"
  echo "  A program without a window holds only some of these libraries."
}

# ---- For the smoke tests ----

# as_normal_user <script arguments ...>: the game refuses to run as root. In a container, start the script again as nobody.
as_normal_user() {
  if [ "$(id -u)" = 0 ]; then
    exec setpriv --reuid=65534 --regid=65534 --clear-groups env HOME=/tmp TMPDIR=/tmp "$0" "$@"
  fi
}

# wait_for <seconds> <command ...>: repeats the command until it succeeds or the time is over.
wait_for() {
  local end=$((SECONDS + $1))
  shift
  until "$@"; do
    [ "$SECONDS" -lt "$end" ] || return 1
    sleep 0.2
  done
}

# game_folder <archive> <game data> <folder>: unpacks the program and puts the game data and a player next to it.
game_folder() {
  local file
  mkdir "$3"
  tar -xzf "$1" --strip-components=1 -C "$3"
  for file in "$2"/*.c4?; do ln -s "$(cd "$2" && pwd)/$(basename "$file")" "$3/"; done
  [ -e "$3/System.c4g" ] || die "$2 holds no game data. Run: agent/get-game-data.sh $2"
  mkdir "$3/Tester.c4p"                                        # The game reads a folder like a packed file.
  printf '[Player]\nName=Tester\n\n[Preferences]\nColor=1\n' > "$3/Tester.c4p/Player.txt"
}
