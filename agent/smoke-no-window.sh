#!/bin/bash
# Smoke test of the program without a window: plays 200 frames of Goldmine, two times with one seed and one time with
# another seed. The same seed must give the same round, the other seed another one.
# Usage: agent/smoke-no-window.sh <archive> <folder with the game data>
set -euo pipefail
. "$(dirname "$0")/lib.sh"
[ $# -eq 2 ] || die "usage: agent/smoke-no-window.sh <archive> <folder with the game data>"
as_normal_user "$@"

WORK="$(mktemp -d)"
PID=""
cleanup() { [ -z "$PID" ] || kill "$PID" 2>/dev/null || true; rm -rf "$WORK"; }
trap cleanup EXIT
game_folder "$1" "$2" "$WORK/game"
cd "$WORK/game"

# c4group: pack the player, then list the packed file.
./c4group Packed.c4p -a Tester.c4p/Player.txt > "$WORK/c4group.log"
./c4group Packed.c4p -l >> "$WORK/c4group.log"
grep -q 'Player.txt' "$WORK/c4group.log" || { cat "$WORK/c4group.log"; die "c4group did not pack the player"; }

fail() { echo "---- the end of Clonk.log"; tail -n 40 Clonk.log || true; die "$*"; }
probe() { kill -0 "$PID" 2>/dev/null || fail "the game stopped"; echo "/dumpmap $WORK/ready.map" >&3; [ -f "$WORK/ready.map" ]; }
logged() { kill -0 "$PID" 2>/dev/null || fail "the game stopped"; grep -q -- "$1" Clonk.log; }
stopped() { ! kill -0 "$PID" 2>/dev/null; }

# play <name> <seed>: writes the state of the round after 200 frames to <name>.txt
play() {
  rm -f Clonk.log "$WORK/ready.map" "$WORK/stdin"
  rm -rf "Player.c4p" && cp Packed.c4p Player.c4p               # The game writes into the player file.
  printf '[General]\nDebugMode=true\nFPS=false\n\n[Network]\nEnableAutomaticUpdate=false\n' > "$WORK/config"
  mkfifo "$WORK/stdin"
  exec 3<> "$WORK/stdin"                                       # Open for reading too: the game never sees an end of file.
  CLONK_SEED="$2" CLONK_LOCKSTEP=1 ./clonk "/config:$WORK/config" /nonetwork Worlds.c4f/Goldmine.c4s Player.c4p \
    <&3 > "$WORK/stdout.log" 2>&1 &
  PID=$!
  wait_for 60 probe || fail "the round did not start"
  echo "/step 200" >&3
  echo "/script [7001, FrameCounter(), ObjectCount(), Random(1000000), GetWealth(0)]" >&3
  echo "/dumpmap $WORK/$1.map" >&3
  wait_for 60 logged '= \[7001,' || fail "no answer to /script"
  wait_for 60 test -f "$WORK/$1.map" || fail "no map"
  echo "/quit" >&3
  wait_for 30 stopped || fail "the game did not stop after /quit"
  wait "$PID" || fail "the game ended with the exit code $?"
  PID=""
  exec 3>&-
  logged_state="$(grep -o '= \[7001,.*' Clonk.log)"
  { echo "state $logged_state"; echo "map $(sha256 "$WORK/$1.map" | cut -d' ' -f1)"; } > "$WORK/$1.txt"
  echo "seed $2: $(tr '\n' ' ' < "$WORK/$1.txt")"
}

play first 1
grep -E 'Version:|Goldmine|Game started|Player join' Clonk.log || true
play second 1
play other 2
grep -q '\[7001, *200,' "$WORK/first.txt" || die "the round is not at frame 200"
cmp -s "$WORK/first.txt" "$WORK/second.txt" || die "two rounds with the same seed differ"
! cmp -s "$WORK/first.txt" "$WORK/other.txt" || die "another seed gave the same round"
echo "Passed: $(basename "$1") plays Goldmine, and the seed fixes the round."
