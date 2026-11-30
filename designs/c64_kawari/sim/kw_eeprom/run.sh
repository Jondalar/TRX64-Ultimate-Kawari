#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# K1.6: Kawari's settings EEPROM (tb_kw_eeprom.v): vicii_kawari.v with HAVE_EEPROM, kw_eeprom.v, trx_io.v page 9, kw_pal.v.
# The image the app writes reaches Kawari's chip and registers (RELOAD), Kawari's persist write lands in the image, the live
# path changes Kawari's registers with no C64 bus cycle, the window answers while the machine's clock stands.
set -e
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../../.." && pwd)
C=$root/cores/icepi
K=$C/vicii-kawari/hdl
D=$root/designs/c64_kawari
out=$here/build
mkdir -p "$out/mem"
# init files the sources read by bare name (Kawari's) and as mem/ (kw_eeprom.v), relative to the run directory
for f in $K/*.bin $K/*.hex; do ln -sf "$f" "$out/"; done
ln -sf "$D/mem/kw_image.mem" "$out/mem/"
kf=
for f in videoram videoram_cpu cpu6502 serration lumareg equalization divide colorreg sprites registers raster \
         pixel_sequencer matrix lightpen hires_pixel_sequencer hires_matrix hires_addressgen cycles comp_sync \
         bus_access border addressgen vicii; do
  kf="$kf $K/$f.v"
done
iverilog -g2012 -o "$out/tb.vvp" -I "$C" -I "$K" "$C/vicii_kawari.vh" "$K/common.vh" $kf "$C/vicii_kawari.v" \
  "$C/kw_eeprom.v" "$D/trx_io.v" "$D/kw_pal.v" "$here/tb_kw_eeprom.v" > "$out/iverilog.log" 2>&1 \
  || { tail -30 "$out/iverilog.log"; exit 1; }
cd "$out"
vvp -n tb.vvp > run.log 2>&1 || true
grep "^ok \|^FAIL" run.log || true
grep -q "^PASS kw_eeprom" run.log || { echo "FAIL kw_eeprom"; exit 1; }
echo "PASS kw_eeprom (the bitstream's image, the app's image after RELOAD, Kawari's persist write, the live path, the stopped clock)"
