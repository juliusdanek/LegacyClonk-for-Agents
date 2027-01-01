#!/bin/bash
# Shows what the programs of a release archive need from the system, and checks what does not need a start of the game.
# Usage: agent/inspect.sh <archive>      Run it on the system that the archive is for.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

ARCHIVE="${1:?Usage: agent/inspect.sh <archive>}"
NAME="$(basename "$ARCHIVE" .tar.gz)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
tar -xzf "$ARCHIVE" -C "$WORK"
cd "$WORK"
[ "$(ls)" = "$NAME" ] || die "the archive must hold one folder $NAME/, but it holds: $(ls)"
cd "$NAME"
for file in BUILD-INFO.txt COPYING TRADEMARK licenses/OpenSSL.txt licenses/libraries/spdlog licenses/libraries/OpenSSL; do
  [ -s "$file" ] || die "$file is missing"
done

case "$NAME" in
  *-no-window) programs=(clonk c4group) ;;
  *-macos-*) programs=(clonk.app/Contents/MacOS/clonk) ;;
  *) programs=(clonk) ;;
esac

# The highest version of a symbol set (GLIBC, GLIBCXX) that a program needs.
highest() { objdump -T "$2" | grep -oE "\($1_[0-9.]+\)" | tr -d '()' | sort -uV | tail -n 1; }

for program in "${programs[@]}"; do
  echo "==== $program"
  [ -x "$program" ] || die "$program is missing or is not executable"
  file "$program"
  if [ "$(uname -s)" = Darwin ]; then
    [ "$(lipo -archs "$program")" = arm64 ] || die "$program is not an arm64 program"
    otool -l "$program" | grep -A 4 LC_BUILD_VERSION
    otool -L "$program"
    # Each library must be one of the system: the program holds all others.
    # shellcheck disable=SC2016  # The dollar signs are for awk.
    foreign="$(otool -L "$program" | awk 'NR > 1 { print $1 }' | grep -vE '^(/usr/lib/|/System/Library/)' || true)"
    [ -z "$foreign" ] || die "$program needs a library that macOS does not have: $foreign"
  else
    libraries="$(ldd "$program")"
    echo "$libraries"
    ! grep -q 'not found' <<< "$libraries" || die "$program needs a library that this system does not have"
    echo "needs: $(objdump -p "$program" | awk '$1 == "NEEDED" { print $2 }' | tr '\n' ' ')"
    glibcxx="$(highest GLIBCXX "$program" || true)"
    echo "highest symbol versions: $(highest GLIBC "$program"), ${glibcxx:-no GLIBCXX (the C++ library is inside the program)}"
    ! objdump -p "$program" | grep -E 'RPATH|RUNPATH' || die "$program holds a library path of the machine that built it"
  fi
done

if [ "$(uname -s)" = Darwin ]; then
  for signed in clonk.app clonk c4group; do
    [ -e "$signed" ] || continue
    codesign --verify --strict --verbose=2 "$signed"
    codesign --display --verbose=2 "$signed" 2>&1 | tee "$WORK/signature"
    grep -q '^Signature=adhoc' "$WORK/signature" || die "$signed has no ad-hoc signature"
  done
fi
echo "Passed: $NAME"
