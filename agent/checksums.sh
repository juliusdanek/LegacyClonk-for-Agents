#!/bin/bash
# Writes SHA256SUMS for the four release archives in a folder. Usage: agent/checksums.sh <folder>
# It stops when an archive is missing or when the folder holds another file.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

cd "${1:?Usage: agent/checksums.sh <folder>}"
rm -f SHA256SUMS
files=()
for name in "${ALL_NAMES[@]}"; do
  [ -s "$name.tar.gz" ] || die "$name.tar.gz is missing in $PWD"
  files+=("$name.tar.gz")
done
[ "$(find . -mindepth 1 | wc -l)" -eq "${#files[@]}" ] || die "$PWD holds a file that is not one of: ${files[*]}"
sha256 "${files[@]}" > SHA256SUMS
cat SHA256SUMS
