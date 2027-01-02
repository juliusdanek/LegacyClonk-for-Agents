#!/bin/bash
# Writes the text of a GitHub release. Usage: agent/release-notes.sh <tag>
# It stops when the tag is not <upstream tag>-agent.<number>.
# MACOS_BUILD=cross: the macOS files come from an Intel Mac, and the text says so. Not set or "native": Apple silicon.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

TAG="${1:?Usage: agent/release-notes.sh <tag>}"
NUMBER="${TAG#"$UPSTREAM_TAG"-agent.}"
if [ "$NUMBER" = "$TAG" ] || ! [[ "$NUMBER" =~ ^[1-9][0-9]*$ ]]; then
  die "the tag must be $UPSTREAM_TAG-agent.<number>, not $TAG"
fi
MACOS_BUILD="${MACOS_BUILD:-native}"
case "$MACOS_BUILD" in native|cross) ;; *) die "MACOS_BUILD must be native or cross, not '$MACOS_BUILD'" ;; esac
RELEASE="https://github.com/$UPSTREAM_REPOSITORY/releases/tag/$UPSTREAM_TAG"
cat <<TEXT
LegacyClonk $UPSTREAM_TAG with changes for programs that play the game. This is not an official LegacyClonk release.

- Based on: [$UPSTREAM_REPOSITORY $UPSTREAM_TAG]($RELEASE), commit $UPSTREAM_COMMIT
- Commit of this fork: $(git -C "$ROOT" rev-parse HEAD)
- Game data: not included. It comes from the [upstream release $UPSTREAM_TAG]($RELEASE): \`content.zip\`, \`Graphics.c4g\` and \`System.c4g\`.

| File | System | Window |
| --- | --- | --- |
| \`LegacyClonk-agent-linux-x86_64-no-window.tar.gz\` | Linux x86-64 | no |
| \`LegacyClonk-agent-linux-x86_64-window.tar.gz\` | Linux x86-64 | yes |
| \`LegacyClonk-agent-macos-arm64-no-window.tar.gz\` | macOS $MACOS_TARGET or later, Apple silicon | no |
| \`LegacyClonk-agent-macos-arm64-window.tar.gz\` | macOS $MACOS_TARGET or later, Apple silicon | yes |

TEXT
if [ "$MACOS_BUILD" = cross ]; then
  cat <<TEXT
The macOS files of this release were built on an Intel Mac for Apple silicon, because GitHub had no Apple silicon runner free.
The build job inspected them but did not start them.

TEXT
fi
cat <<TEXT
\`SHA256SUMS\` holds the SHA-256 sums of the four archives. Each archive holds \`BUILD-INFO.txt\` with the versions of its build.
How to unpack and use the files: \`agent/README.md\` in the source code.

'Clonk' is a registered trademark of Matthes Bender.
TEXT
