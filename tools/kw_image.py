#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""The image of Kawari's settings EEPROM that the bitstream starts with (K1.6: cores/icepi/kw_eeprom.v reads it as
mem/kw_image.mem). Written once by hand, checked in; run it again only when the defaults change:

    python3 tools/kw_image.py designs/c64_kawari/mem/kw_image.mem

The bytes are what Kawari's own utility (v1.20, disks/util/common/init.c do_init) writes into an empty EEPROM when the user
initializes it as PAL on a REV_4 board (Kawari's LG variant): the magic "VIC2", DISPLAY_FLAGS 0x80, DISPLAY_FLAGS2 0, CFG_VERSION
0xFE, the chip 6569R3, and per chip model (bank 0-3 = 6567R8, 6569R3, 6567R56A, 6569R1) the palette, the lumas (luma_rev4),
phases, amplitudes, black level and burst amplitude of disks/util/common/data.c (Randy Rossi, GPL-3.0). What the utility leaves
erased (0xFF) and Kawari's registers pass would still write into a register is set to that register's value after Kawari's
reset instead, so the pass changes nothing the reset set: the co-processor's start vector 0x0000, its control 0x01 (held in
reset), its speed 0 (registers 0x20-0x22, 0x2B of every bank), the hires cursor 0 (0x85, 0x86) and the extended palettes 0
(0xD0-0xDF). Everything else is 0xFF, as erased.
"""
import os
import sys

COLORS = [0, 0, 0, 0, 63, 63, 63, 0, 43, 10, 10, 0, 24, 54, 51, 0, 44, 15, 45, 0, 18, 49, 18, 0, 13, 14, 49, 0, 57, 59, 19, 0,
          45, 22, 7, 0, 26, 14, 2, 0, 58, 29, 27, 0, 19, 19, 19, 0, 33, 33, 33, 0, 41, 62, 39, 0, 28, 31, 57, 0, 45, 45, 45, 0]
LUMA_REV4 = [
    [0x15, 0x3f, 0x2e, 0x3a, 0x31, 0x36, 0x2b, 0x3c, 0x31, 0x2b, 0x36, 0x2e, 0x35, 0x3c, 0x35, 0x3a],
    [0x19, 0x3f, 0x30, 0x3a, 0x33, 0x37, 0x2d, 0x3c, 0x33, 0x2d, 0x37, 0x30, 0x36, 0x3c, 0x36, 0x3a],
    [0x15, 0x3f, 0x2a, 0x3b, 0x35, 0x35, 0x2a, 0x3b, 0x35, 0x2a, 0x35, 0x2a, 0x35, 0x3b, 0x35, 0x3b],
    [0x1e, 0x3f, 0x2e, 0x3c, 0x37, 0x37, 0x2e, 0x3c, 0x37, 0x2e, 0x37, 0x2e, 0x37, 0x3c, 0x37, 0x3c]]
PHASE = [
    [0x00, 0x00, 0x50, 0xd0, 0x26, 0xa0, 0xf1, 0x78, 0x5b, 0x6c, 0x50, 0x00, 0x00, 0xa8, 0xf1, 0x00],
    [0x00, 0x00, 0x43, 0xc4, 0x26, 0xa8, 0xf4, 0x7b, 0x57, 0x6a, 0x44, 0x00, 0x00, 0xac, 0xf9, 0x00],
    [0x00, 0x00, 0x4a, 0xcd, 0x25, 0xad, 0xf0, 0x76, 0x5b, 0x68, 0x4d, 0x00, 0x00, 0xac, 0xf5, 0x00],
    [0x00, 0x00, 0x45, 0xc4, 0x27, 0xaf, 0xf9, 0x79, 0x5d, 0x68, 0x46, 0x00, 0x00, 0xac, 0xfd, 0x00]]
AMPLITUDE = [
    [0x00, 0x00, 0x0d, 0x0c, 0x0f, 0x0f, 0x0f, 0x0e, 0x0f, 0x0b, 0x0c, 0x00, 0x00, 0x0e, 0x0d, 0x00],
    [0x00, 0x00, 0x0e, 0x0f, 0x0c, 0x0c, 0x0d, 0x0e, 0x0e, 0x0e, 0x0f, 0x00, 0x00, 0x0f, 0x0c, 0x00],
    [0x00, 0x00, 0x0d, 0x0f, 0x0d, 0x0e, 0x0d, 0x0d, 0x0e, 0x0e, 0x0d, 0x00, 0x00, 0x0d, 0x0d, 0x00],
    [0x00, 0x00, 0x0d, 0x0d, 0x0c, 0x0e, 0x0d, 0x0c, 0x0e, 0x0c, 0x0d, 0x00, 0x00, 0x0e, 0x0d, 0x00]]
BLACK_LEVELS = [0x15, 0x19, 0x15, 0x1e]
BURST_LEVELS = [0x0a, 0x0a, 0x0a, 0x0b]
CHIP_6569R3 = 1


def image():
    m = [0xFF] * 1024
    m[0:4] = [86, 73, 67, 50]          # "VIC2"
    m[0x04] = 0x80                     # DISPLAY_FLAGS: DEFAULT_DISPLAY_FLAGS (white line)
    m[0x06] = 0x00                     # DISPLAY_FLAGS2
    m[0x07] = 0xFE                     # CFG_VERSION (utility 1.6, MY_CFG_VERSION)
    m[0x1F] = CHIP_6569R3              # CHIP_MODEL
    for c in range(4):
        b = c * 256
        m[b + 0x20], m[b + 0x21], m[b + 0x22], m[b + 0x2B] = 0x00, 0x00, 0x01, 0x00
        for r in range(64):
            if r % 4 != 3:
                m[b + 0x40 + r] = COLORS[r]
        m[b + 0x80] = BLACK_LEVELS[c]
        m[b + 0x81] = BURST_LEVELS[c]
        m[b + 0x85] = m[b + 0x86] = 0x00
        for i in range(16):
            m[b + 0xA0 + i] = LUMA_REV4[c][i]
            m[b + 0xB0 + i] = PHASE[c][i]
            m[b + 0xC0 + i] = AMPLITUDE[c][i]
            m[b + 0xD0 + i] = 0x00
    return m


def check_colors_bin(path):
    """The palette must be Kawari's reset palette (colors.bin: 24 bits a line, R6 G6 B6 and 6 unused)."""
    rows = [l.strip() for l in open(path) if l.strip()]
    for i, row in enumerate(rows[:16]):
        rgb = [int(row[0:6], 2), int(row[6:12], 2), int(row[12:18], 2)]
        if rgb != COLORS[4 * i:4 * i + 3]:
            sys.exit("kw_image.py: colour %d is %s here, %s in %s" % (i, COLORS[4 * i:4 * i + 3], rgb, path))


def main(argv):
    if len(argv) != 1:
        sys.exit(__doc__)
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    check_colors_bin(os.path.join(root, "cores/icepi/vicii-kawari/hdl/colors.bin"))
    m = image()
    with open(argv[0], "w") as f:
        f.write("// Kawari's EEPROM image after configuration (tools/kw_image.py; K1.6)\n")
        for a in range(0, 1024, 16):
            f.write(" ".join("%02x" % v for v in m[a:a + 16]) + "\n")


if __name__ == "__main__":
    main(sys.argv[1:])
