#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# PROVENANCE: TRX64-Ultimate ci/ephemeral/vivado_parity.py (branch u27-hetzner, 45ee98e; Alex Damhuis' code in both repositories), K2. Changed
# here: the designs are the ones the two entries hold (c64_kawari), not a fixed three; the readers of TRX64-Ultimate's vivado_report.py (its
# F-b report, not ported) are in this file.
"""K2: is the Hetzner server's Vivado the builder's? One entry built on the server against the builder's release of the same key.

    ci/ephemeral/vivado_parity.py HZ_DIR BUILDER_DIR

HZ_DIR       the entry c64uk-<key> that ci/ephemeral/vivado_build.sh --parity built (bitstreams, wns.txt, key, <design>.utilization.rpt)
BUILDER_DIR  the builder's release <prefix>bit-c64uk-<key>: its bitstreams, wns.txt, key, and reports.tar.gz unpacked

The designs: every name in either wns.txt and every <design>.bit of either directory (none at all is no parity). Per design: WNS (wns.txt), the
utilization (Slice LUTs, Slice Registers, Block RAM Tile, DSPs: the first such row of <design>.utilization.rpt) and the configuration data after
the sync word, byte for byte. Parity, exit 0: the same key, and for every design the same WNS, the same utilization and the same configuration
data but at most TIMESTAMPED bytes: c64_kawari sets BITSTREAM.CONFIG.USR_ACCESS TIMESTAMP (designs/c64_kawari/pins.xdc), whose word and the
CRC after it differ in every build (8 bytes, measured by TRX64-Ultimate's U20 F-b on c64_basic, the same setting). Else exit 1. Markdown on
stdout.
"""
import os
import re
import sys

TIMESTAMPED = {"c64_kawari": 8}      # bytes that differ in every build: USR_ACCESS TIMESTAMP and its CRC
UTIL = ("Slice LUTs", "Slice Registers", "Block RAM Tile", "DSPs")
SYNC = bytes.fromhex("aa995566")


def read(path):
    try:
        with open(path) as f:
            return f.read()
    except OSError:
        return None


def wns(d):
    t = read(os.path.join(d, "wns.txt"))
    return dict(line.split()[:2] for line in (t or "").splitlines() if len(line.split()) >= 2)


def util(d, design):
    t = read(os.path.join(d, design + ".utilization.rpt"))
    res = {}
    for name in UTIL:
        m = re.search(r"^\| " + re.escape(name) + r"\s*\|\s*([0-9.]+)", t or "", re.M)
        res[name] = m.group(1) if m else "-"
    return res


def bitbody(path):
    """The .bit file from its sync word on; None if the file is missing."""
    try:
        with open(path, "rb") as f:
            b = f.read()
    except OSError:
        return None
    i = b.find(SYNC)
    return b[i:] if i >= 0 else b


def designs(*dirs):
    out = set()
    for d in dirs:
        out |= set(wns(d))
        out |= {n[:-4] for n in os.listdir(d) if n.endswith(".bit")}
    return sorted(out)


def compare(hz, bld):
    rows, ok = [], True
    kh, kb = ((read(os.path.join(d, "key")) or "-").strip() for d in (hz, bld))
    if kh != kb or kh == "-":
        ok = False
    wh, wb = wns(hz), wns(bld)
    names = designs(hz, bld)
    if not names:
        ok = False
    for design in names:
        uh, ub = util(hz, design), util(bld, design)
        a, b = bitbody(os.path.join(hz, design + ".bit")), bitbody(os.path.join(bld, design + ".bit"))
        if a is None or b is None:
            bits, good_bits = "a bitstream is missing", False
        elif len(a) != len(b):
            bits, good_bits = "length %d against %d" % (len(a), len(b)), False
        else:
            diff = [i for i in range(len(a)) if a[i] != b[i]]
            bits = "equal" if not diff else "%d bytes differ (offsets %s%s)" % (
                len(diff), ", ".join(str(i) for i in diff[:8]), ", ..." if len(diff) > 8 else "")
            good_bits = len(diff) <= TIMESTAMPED.get(design, 0)
        good_wns = design in wh and wh.get(design) == wb.get(design)
        good_util = uh == ub and "-" not in uh.values()
        ok = ok and good_bits and good_wns and good_util
        rows.append((design, wh.get(design, "-"), wb.get(design, "-"), uh, ub, bits, good_wns and good_util and good_bits))
    return ok, kh, kb, rows


def main():
    if len(sys.argv) != 3 or not all(os.path.isdir(d) for d in sys.argv[1:]):
        sys.exit("usage: vivado_parity.py HZ_DIR BUILDER_DIR (both directories)")
    ok, kh, kb, rows = compare(sys.argv[1], sys.argv[2])
    p = print
    p("### Parity: Vivado on this server against the builder's release")
    p()
    p("Key: Hetzner `%s`, builder `%s`%s." % (kh, kb, "" if kh == kb else " (**not the same gateware**)"))
    p()
    p("| design | WNS Hetzner | WNS builder | LUT / FF / BRAM / DSP Hetzner | builder | configuration data after the sync word | same |")
    p("|---|---|---|---|---|---|---|")
    for design, wh, wb, uh, ub, bits, same in rows:
        p("| %s | %s | %s | %s | %s | %s | %s |" % (design, wh, wb, " / ".join(uh[k] for k in UTIL), " / ".join(ub[k] for k in UTIL),
                                                   bits, "yes" if same else "**no**"))
    if not rows:
        p("| (no design in either entry) | | | | | | **no** |")
    p()
    p("**Parity: %s.** (%s may differ in 8 bytes: the USR_ACCESS timestamp and the CRC after it.)" % (
        "yes" if ok else "NO", ", ".join(sorted(TIMESTAMPED))))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
