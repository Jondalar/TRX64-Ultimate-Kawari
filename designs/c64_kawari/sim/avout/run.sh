#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# U23: av_out.v (tb_av_out.v) in each System Mode: sync widths and period, RGB and Y/C levels, burst, composite, the halt; K1 D15/D16:
# a hires line, a Kawari colour register write, Kawari's luma, amplitude and phase. K1.8: the 6567R56A's raster (64 x 262) at NTSC and
# PAL-60, Kawari's white line, Kawari's NTSC-50 flag on PAL.
set -e
here=$(cd "$(dirname "$0")" && pwd)
d=$(cd "$here/../.." && pwd)
out=$here/build
mkdir -p "$out"
iverilog -g2012 -o "$out/tb.vvp" "$d/sim/tb_av_out.v" "$d/av_out.v" "$d/kw_pal.v"
fail=0
run() {   # name, vm, plusargs
  vvp -n "$out/tb.vvp" +vm=$2 $3 > "$out/$1.log" 2>&1 || true
  grep -h "^vm \|^FAIL" "$out/$1.log"
  grep -q "^PASS av_out vm $2" "$out/$1.log" || fail=1
}
for vm in 0 1 2 3; do run vm$vm $vm ""; done
run r56_ntsc 1 "+r56"
run r56_pal60 2 "+r56 +wl"
run n50 0 "+n50 +wl"
[ $fail = 0 ] || { echo "FAIL avout"; exit 1; }
echo "PASS avout (PAL, NTSC, PAL-60, NTSC-50, 6567R56A at NTSC and PAL-60: sync, RGB, Y/C, burst, composite, halt, hires, Kawari palette and composite registers, white line, NTSC-50 flag)"
