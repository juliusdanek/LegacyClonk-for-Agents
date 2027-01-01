#!/bin/bash
# Makes the release archive of a program that agent/build-linux.sh or agent/build-macos.sh built on this system.
# Usage: agent/package.sh <no-window|window>     Output: agent/out/dist/<name>.tar.gz
# The archive holds one folder <name>/ with the programs, BUILD-INFO.txt, COPYING, TRADEMARK and licenses/.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

NAME="$(archive_name "${1:-}")"
STAGE="$OUT/stage/$NAME"
DIST="$OUT/dist"
[ -f "$STAGE/BUILD-INFO.txt" ] || die "nothing is built in $STAGE. Run the build script first."

# 1. The license notices: those of this repository, and those of the libraries inside the program.
cp "$ROOT/COPYING" "$ROOT/TRADEMARK" "$STAGE/"
cp "$ROOT"/licenses/*.txt "$STAGE/licenses/"
cp "$ROOT"/deps/lc_licenses/* "$STAGE/licenses/libraries/"
chmod -R u=rwX,go=rX "$STAGE"

# 2. The archive. It is a .tar.gz on macOS too: a .zip loses the executable bits in some unpack tools, for example
# the zipfile module of Python. No user name goes into it.
mkdir -p "$DIST"
if [ "$(uname -s)" = Darwin ]; then
  export COPYFILE_DISABLE=1                                    # No ._ files with the attributes of macOS.
  tar -czf "$DIST/$NAME.tar.gz" --no-mac-metadata --no-xattrs --uid 0 --gid 0 --uname root --gname root \
    -C "$OUT/stage" "$NAME"
else
  # The same input gives the same archive: sorted names and the date of the commit.
  tar -cf - --sort=name --owner=root:0 --group=root:0 --mtime="@$(git -C "$ROOT" log -1 --format=%ct)" \
    -C "$OUT/stage" "$NAME" | gzip -9n > "$DIST/$NAME.tar.gz"
fi
tar -tzvf "$DIST/$NAME.tar.gz"
(cd "$DIST" && sha256 "$NAME.tar.gz")
