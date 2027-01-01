#!/bin/bash
# Downloads the game data of the upstream release into a folder. Usage: agent/get-game-data.sh <folder>
# The folder then holds all data files that the game needs next to its program. This fork does not publish them.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

DATA="${1:?Usage: agent/get-game-data.sh <folder>}"
RELEASE="https://github.com/$UPSTREAM_REPOSITORY/releases/download/$UPSTREAM_TAG"
mkdir -p "$DATA"
fetch "$RELEASE/content.zip" "$CONTENT_ZIP_SUM"
unzip -q -o "$FETCHED" -d "$DATA"
fetch "$RELEASE/Graphics.c4g" "$GRAPHICS_C4G_SUM"
cp "$FETCHED" "$DATA/"
fetch "$RELEASE/System.c4g" "$SYSTEM_C4G_SUM"
cp "$FETCHED" "$DATA/"
chmod -R a+rX "$DATA"
echo "Game data of $UPSTREAM_TAG: $DATA"
