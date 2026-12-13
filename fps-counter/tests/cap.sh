#!/bin/sh
# shellcheck disable=SC2015,SC2154 # ok and bad never fail, so A && ok || bad is safe; hosted.sh sets the reasons
# The menu's Real Frame Limit, held by our library in a game that would present 120 fps, on
# the x86_64 slice Wine games run in: the app's control block says no cap, then 30, then 60,
# live, and the frame counter beside it counts each whole second.
# Usage: cap.sh <framegen.dylib> <winemetal.so stand-in> <fps-counter.dylib> <capgame> <folder with fps-present.x86_64>
set -u
lib="$1"
stub="$2"
counter="$3"
capgame="$4"
app="$5/fps-present.x86_64"

fails=0
ok() { printf '  ok    %s\n' "$1"; }
bad() { printf '  FAIL  %s\n         want [%s]\n         got  [%s]\n' "$1" "$2" "$3"; fails=$((fails + 1)); }

# shellcheck disable=SC1091 # linted on its own
. "$(dirname "$0")/hosted.sh"

if ! "$app" locked 60 0 > /dev/null 2>&1; then
  echo "==> frame cap: skipped, the x86_64 test app does not run here (no Rosetta or no Metal device)"
  exit 0
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

echo "== frame cap (x86_64) =="
dir="$work/samples"
mkdir -p "$dir"
# Seconds 1-3 without a cap, 5-7 at 30, 9-11 at 60; seconds 4 and 8 hold a change
"$capgame" "$dir" 0@0 30@3.5 60@7.5 -- env DYLD_INSERT_LIBRARIES="$lib:$stub:$counter" CARTOUCHE_FRAMEGEN=1 \
  CARTOUCHE_FRAMEGEN_INTERPOLATE=0 CARTOUCHE_OVERLAY_CONTROL=1 CARTOUCHE_FPS_DIR="$dir" \
  "$app" locked 120 13 > "$work/out" 2> "$work/log"
rc=$?
[ "$rc" -eq 0 ] && ok "the game ran to its end" || bad "the game ran to its end" "exit 0" "$rc"
grep -q "framegen: active backend=DXMT" "$work/log" && ok "the library took the game's presents" \
  || bad "the library took the game's presents" "framegen: active backend=DXMT" "$(grep framegen: "$work/log" | head -3 | tr '\n' ' ')"

set -- "$dir"/samples-*
file="$1"
second() { grep -v '^#' "$file" | sed -n "$1p" | cut -d' ' -f2; }
# Usage: band <name> <most> <least> <first second> <last second> [<reached>]: no second above most, none
# under least, and one at reached or more (most - 2 by default), so a busy Mac slowing a second does not fail
band() {
  got=""
  inside=1
  top=0
  for s in $(seq "$4" "$5"); do
    v=$(second "$s")
    got="$got${got:+ }${v:-none}"
    [ -n "$v" ] && [ "$v" -ge "$3" ] && [ "$v" -le "$2" ] || inside=0
    [ -n "$v" ] && [ "$v" -gt "$top" ] && top=$v
  done
  reached=${6:-$(($2 - 2))}
  [ "$top" -ge "$reached" ] || inside=0
  if ! pacing_exact; then
    skip "$1 (got $got)" "$pacing_why"
  elif [ "$inside" -eq 1 ]; then
    ok "$1 ($got)"
  else
    bad "$1" "every second $3..$2, one at $reached or more" "$got"
  fi
}
band "no cap: the game's own 120 fps, far above any cap" 122 90 1 3 90
band "cap 30, set live: held at 30 from the next whole second" 31 24 5 7
band "cap 60, set live: held at 60" 61 48 9 11

if [ "$fails" -eq 0 ]; then
  echo "==> frame cap: all assertions hold$(skipped_note)"
else
  echo "==> frame cap: $fails failed"
  exit 1
fi
