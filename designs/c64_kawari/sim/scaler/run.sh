#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# U16: vic_scaler.v on hdmi_timing.v (tb_scaler.v), every row of U16 D2 and K1.8 (the 6567R56A's rows 12-15) at every scale (Integer,
# Fit, Fill), two frames each after the lock; five of the runs also change the scale (three that move the align line, two that keep it)
# and two check Kawari's palette writes and the scan lines; eight runs show a hires picture (K1.5: two pixels a dot; K1.8: 576p and 480p
# crop the window and show every half pixel); six runs restart the VIC under the running output (K1 D26: Kawari's RELOAD) and must be
# aligned again; then the four negative controls (+mut) must fail. JOBS runs in parallel (default 4).
set -e
here=$(cd "$(dirname "$0")" && pwd)
d=$(cd "$here/../.." && pwd)
out=$here/build
mkdir -p "$out"
iverilog -g2012 -y "$d" -y "$d/sim" -I "$d" -o "$out/tb.vvp" "$d/sim/tb_scaler.v"
cases="0:0 0:1:2 0:2 1:0 1:1 1:2 2:0 2:1:2:x 2:2 6:0 6:1 6:2 7:0 7:1 7:2 8:0 8:1:0:x 8:2 9:0:1 9:1 9:2 12:0 12:1 12:2 13:0 13:1 13:2 14:0 14:1:2 14:2 15:0 15:1 15:2"
ctls="2:1:1 0:1:2 8:2:3 0:1:4"
jcases="0:1 2:2 7:1 9:0 13:1 15:2"
hcases="0:1 2:1 7:1 8:2 9:0 0:2 6:1 14:1"
jobs=${JOBS:-4}
for c in $cases; do
  m=$(echo $c | cut -d: -f1); s=$(echo $c | cut -d: -f2); s2=$(echo $c | cut -d: -f3); x=$(echo $c | cut -d: -f4)
  a="+mode=$m +sc=$s"; [ -n "$s2" ] && a="$a +sc2=$s2"; [ -n "$x" ] && a="$a +extra"
  echo "m${m}_s${s} $a"
done > "$out/cases.txt"
for c in $hcases; do
  m=$(echo $c | cut -d: -f1); s=$(echo $c | cut -d: -f2)
  echo "h${m}_s${s} +mode=$m +sc=$s +hires"
done >> "$out/cases.txt"
for c in $jcases; do
  m=$(echo $c | cut -d: -f1); s=$(echo $c | cut -d: -f2)
  echo "j${m}_s${s} +mode=$m +sc=$s +jump"
done >> "$out/cases.txt"
for c in $ctls; do
  m=$(echo $c | cut -d: -f1); s=$(echo $c | cut -d: -f2); u=$(echo $c | cut -d: -f3)
  j=""; [ "$u" = 4 ] && j=" +jump"
  echo "ctl${u}_m${m}_s${s} +mode=$m +sc=$s +mut=$u +nf=1$j"
done >> "$out/cases.txt"
# each line: <log> <args>; xargs runs JOBS of them at once
xargs -P "$jobs" -L 1 sh -c 'log=$0; cd "'"$d/sim"'" && timeout 1800 nice -n 15 vvp -n "'"$out/tb.vvp"'" "$@" > "'"$out"'/$log.log" 2>&1 || true' < "$out/cases.txt"
fail=0
for c in $cases; do
  m=$(echo $c | cut -d: -f1); s=$(echo $c | cut -d: -f2)
  l="$out/m${m}_s${s}.log"
  if grep -q "^PASS scaler" "$l"; then grep -h "^mode \|^scale change\|^Kawari palette" "$l"; else grep -h "^FAIL" "$l" | head -5; echo "FAIL scaler m$m s$s"; fail=1; fi
done
for c in $hcases; do
  m=$(echo $c | cut -d: -f1); s=$(echo $c | cut -d: -f2)
  l="$out/h${m}_s${s}.log"
  if grep -q "^PASS scaler.*+hires" "$l"; then grep -h "^mode " "$l"; else grep -h "^FAIL" "$l" | head -5; echo "FAIL scaler hires m$m s$s"; fail=1; fi
done
for c in $jcases; do
  m=$(echo $c | cut -d: -f1); s=$(echo $c | cut -d: -f2)
  l="$out/j${m}_s${s}.log"
  if grep -q "^PASS scaler.*+jump" "$l"; then grep -h "^VIC restart" "$l" | sed "s/^/mode $m scale $s: /"; else grep -h "^FAIL" "$l" | head -5; echo "FAIL scaler VIC restart m$m s$s"; fail=1; fi
done
for c in $ctls; do
  m=$(echo $c | cut -d: -f1); s=$(echo $c | cut -d: -f2); u=$(echo $c | cut -d: -f3)
  l="$out/ctl${u}_m${m}_s${s}.log"
  # (the control's own FAIL line is not echoed: ci/sims.sh takes any FAIL in the output as the bench's)
  if grep -q "^FAIL scaler mode" "$l"; then echo "control +mut=$u (mode $m scale $s) caught: $(grep -m1 '^FAIL mode' "$l" | sed 's/^FAIL mode [0-9]* scale [0-9]*: //')"
  else echo "FAIL control +mut=$u (mode $m scale $s) not caught"; fail=1; fi
done
[ $fail = 0 ] || { echo "FAIL scaler"; exit 1; }
echo "PASS scaler (11 rows x 3 scales, 5 scale changes, Kawari palette writes and scan lines, 8 hires runs, 6 VIC restarts, 4 controls caught)"
