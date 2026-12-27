#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# The Vivado builds, in vivado-env:2024.1.
#
#   ci/bitstream.sh c64u        every designs/*/build.tcl, XC7A50T
#   ci/bitstream.sh c64u_100t   the same designs for the XC7A100T (K16); every file name gets _100t
#
# A bitstream is built only when something that goes into it changed
# (gateware_key in lib.sh): a push that only moves the software, the docs, the
# benches, the CI or the comments of the RTL (K5: the key hashes code only) gets
# the bitstream of the last good build with the same key from /cache/bit/. A bitstream with failed timing is not a good build: WNS < 0
# fails the stage and is not cached.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

board="${1:?c64u or c64u_100t}"
case "$board" in
  c64u) part=xc7a50tfgg484-1; suffix=""; entry=c64uk; designs=("$ROOT"/designs/*/build.tcl) ;;
  c64u_100t) part=xc7a100tfgg484-1; suffix="_100t"; entry=c64uk_100t; designs=("$ROOT"/designs/*/build.tcl)
        export TRX_PART="$part" TRX_BUILD=build_100t ;;
  *) echo "unknown board $board" >&2; exit 2 ;;
esac
out="$(stage_dir "bit-$board")"

key="$(gateware_key "$part")"
# the entry: c64uk-<key> for the C64U (the builder row "kawari" and ci/keys.sh name it so; TRX64-Ultimate's is c64u-<key>), c64uk_100t-<key> for the XC7A100T
cache="${CI_BIT_CACHE:-/cache/bit}/$entry-$key"
echo "gateware key $key ($part)"
echo "$key" > "$out/key"
if [ -f "$cache/DONE" ]; then
  echo "=== $board: nothing that goes into the bitstream changed since $(cat "$cache/from"); using $cache"
  cp "$cache"/* "$out/"
  echo "cache $(cat "$cache/from")" > "$out/from"
else
  heavy_lock
  export HOME=/tmp/vivado-home
  export TRX_CACHE="${TRX_CACHE:-/cache}"
  mkdir -p "$HOME"
  for tcl in "${designs[@]}"; do
    d="$(dirname "$tcl")"; n="$(basename "$d")"
    b="$d/${TRX_BUILD:-build}"
    echo "=== $n ($board)"
    # Vivado opens its log before build.tcl runs: the directory has to exist
    # (without it: "CRITICAL WARNING [Common 17-183] Failed to open handle build/vivado.log")
    mkdir -p "$b"
    (cd "$d" && vivado -mode batch -nojournal -log "${TRX_BUILD:-build}/vivado.log" -source build.tcl) \
      | grep -E "^(ERROR|CRITICAL WARNING|===)" || true
    if ! test -f "$b/$n.bit"; then
      echo "no bitstream for $n; post-synthesis utilization:"
      grep -E "^\| (Slice LUTs|LUT as Memory|Slice Registers|Block RAM Tile|DSPs|Bonded IOB) " \
        "$b/utilization_synth.rpt" 2>/dev/null || true
      echo "post-synthesis utilization by module (top of the hierarchy):"
      head -60 "$b/utilization_hier_synth.rpt" 2>/dev/null || true
      tail -40 "$b/vivado.log" 2>/dev/null || true
      exit 1
    fi
    grep -m1 -E "^Slack" "$b/timing.rpt" || true
    wns="$({ grep -A2 'WNS(ns)' "$b/timing.rpt" || true; } | sed -n 3p | awk '{print $1}')"
    echo "WNS $n$suffix: ${wns:-none} ns"
    grep -E "^=== (impl pass|kept:)" "$b/vivado.log" 2>/dev/null || true
    echo "$n$suffix ${wns:-none}" >> "$out/wns.txt"
    # the reports go out whether timing passed or not
    cp "$b/timing.rpt" "$out/$n$suffix.timing.rpt"
    cp "$b/utilization.rpt" "$out/$n$suffix.utilization.rpt"
    for r in utilization_hier utilization_synth utilization_hier_synth design_analysis qor_suggestions cdc; do
      cp "$b/$r.rpt" "$out/$n$suffix.$r.rpt" 2>/dev/null || true
    done
    gzip -c "$b/vivado.log" > "$out/$n$suffix.vivado.log.gz" 2>/dev/null || true
    # where the time goes: Vivado's own timer per command, elapsed
    grep -E '^(create_project|link_design|generate_target|synth_ip|synth_design|opt_design|place_design|phys_opt_design|route_design|write_checkpoint|write_bitstream|report_[a-z_]+): Time \(s\)' "$b/vivado.log" \
      | sed -E 's/^([a-z_]+): Time \(s\): cpu = ([0-9:.]+) ; elapsed = ([0-9:.]+).*/\1 \3 (cpu \2)/' > "$out/$n$suffix.steps.txt" || true
    echo "--- Vivado steps, $n$suffix (elapsed)"; cat "$out/$n$suffix.steps.txt"
    if [ -n "$wns" ] && awk -v w="$wns" 'BEGIN { exit !(w < 0) }'; then
      echo "utilization of the failed build (the package is not made):"
      grep -E "^\| (Slice LUTs|Slice Registers) " "$b/utilization.rpt" || true
      echo "timing failed for $n$suffix (WNS $wns ns); worst paths:"
      grep -A14 "Slack (VIOLATED)" "$b/timing.rpt" \
        | grep -E "Slack \(VIOLATED\)|Source:|Destination:|Path Group:|Requirement:|Data Path Delay:|Logic Levels:" \
        | head -48 || true
      exit 1
    fi
    cp "$b/$n.bit" "$out/$n$suffix.bit"
  done
  (cd "$out" && sha256sum *.bit > SHA256SUMS)
  git -C "$ROOT" rev-parse --short=8 HEAD > "$out/from"
  cache_put "$out" "$cache"
  : > "$cache/DONE"
  echo "built $(cat "$out/from")" > "$out/from"
fi
ls -l "$out"
: > "$out/DONE"

echo "=== bit-$board done in $(lap)"
