#!/bin/bash
# Smoke test of the program with a window: starts Goldmine with a command pipe and sends a script line through the pipe.
# On Linux without a screen, the script starts itself again under xvfb-run.
# Usage: agent/smoke-window.sh <archive> <folder with the game data>
set -euo pipefail
. "$(dirname "$0")/lib.sh"
[ $# -eq 2 ] || die "usage: agent/smoke-window.sh <archive> <folder with the game data>"
as_normal_user "$@"
if [ "$(uname -s)" = Linux ] && [ -z "${DISPLAY:-}" ]; then
  exec xvfb-run -a -s "-screen 0 1024x768x24" "$0" "$@"
fi

WORK="$(mktemp -d)"
PID=""
cleanup() { [ -z "$PID" ] || kill "$PID" 2>/dev/null || true; rm -rf "$WORK"; }
trap cleanup EXIT
game_folder "$1" "$2" "$WORK/game"
cd "$WORK/game"
PROGRAM=./clonk
[ ! -d clonk.app ] || PROGRAM=clonk.app/Contents/MacOS/clonk

fail() {
  echo "---- the end of the output"; tail -n 20 "$WORK/stdout.log" || true
  echo "---- the end of Clonk.log"; tail -n 40 Clonk.log || true
  die "$*"
}
logged() {
  if ! kill -0 "$PID" 2>/dev/null; then
    local code=0
    wait "$PID" || code=$?
    PID=""
    fail "the game stopped with the exit code $code"
  fi
  grep -q -- "$1" Clonk.log 2>/dev/null
}

printf '[General]\nDebugMode=false\n\n[Network]\nEnableAutomaticUpdate=false\n' > "$WORK/config"
mkfifo -m 600 "$WORK/commands"
CLONK_COMMAND_PIPE="$WORK/commands" CLONK_SEED=1 "$PROGRAM" "/config:$WORK/config" /nonetwork \
  Worlds.c4f/Goldmine.c4s Tester.c4p > "$WORK/stdout.log" 2>&1 &
PID=$!
wait_for 90 logged 'clonk-harness: commands come from' || fail "the game did not open the command pipe"
wait_for 90 logged 'Player join: Tester' || fail "the round did not start"
exec 3<> "$WORK/commands"
echo '/script [7002, 6*7, FrameCounter()]' >&3
wait_for 30 logged '= \[7002, *42,' || fail "no answer to the script line from the pipe"
grep -E 'Version:|OpenGL|commands come from|Player join|= \[7002' Clonk.log
kill "$PID"
wait "$PID" || true
PID=""
echo "Passed: $(basename "$1") starts a round and reads commands from the pipe."
