#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# PROVENANCE: trx64-mc/c64scpu tools/cor_part.py (27f1e5b; Alex Damhuis' code in both repositories), K16. Added here: same-core.
"""The SDK's cor_pack.py for a .cor of the XC7A100T (K16, MultiCore T53).

  cor_part.py <the SDK's tools/cor_pack.py> pack-large ... | check FILE
  cor_part.py same-core A.cor B.cor     both hold the same records but the bitstream (5) and the manifest (1), whose fields differ in the FPGA's only

An SDK whose cor_pack knows both parts (cor_pack.PARTS) gets `--fpga xc7a100t`. The SDKs without it (0.10.0 is one) compare every bitstream with the constant
IDCODE_XC7A50T and write "xc7a50t" into the manifest: there the constant is set to the 100T's IDCODE and pack_large's argument fpga to its name, for
this process only. The 50T never runs through here (pack_cor.sh)."""
import inspect
import os
import sys

FPGA, IDCODE = "xc7a100t", 0x03631093
PART_FIELDS = {"fpga", "idcode", "map", "bit_size", "bit_sha256"}      # what the manifest says about the bitstream and its FPGA


def same_core(a, b):
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import emu_ops
    try:
        (ma, ra, _), (mb, rb, _) = emu_ops.read_cor(a), emu_ops.read_cor(b)
    except emu_ops.Failed as e:
        raise SystemExit("cor_part.py: %s" % e)
    recs = sorted(t for t in set(ra) | set(rb) if t not in (1, 5) and ra.get(t) != rb.get(t))
    keys = sorted(k for k in set(ma) | set(mb) if k not in PART_FIELDS and ma.get(k) != mb.get(k))
    if recs or keys:
        raise SystemExit("cor_part.py: not the same core: records %s, manifest fields %s differ" % (recs, keys))
    if (ma.get("fpga"), mb.get("fpga")) != ("xc7a50t", FPGA):
        raise SystemExit("cor_part.py: the FPGAs are %r and %r, not xc7a50t and %s" % (ma.get("fpga"), mb.get("fpga"), FPGA))
    print("same core, version %s: %s (%s) and %s (%s)" % (ma["version"], os.path.basename(a), ma["idcode"], os.path.basename(b), mb["idcode"]))
    return 0


def main(argv):
    if len(argv) == 3 and argv[0] == "same-core":
        return same_core(argv[1], argv[2])
    if len(argv) < 2:
        raise SystemExit(__doc__)
    sys.path.insert(0, os.path.dirname(os.path.abspath(argv[0])))
    import cor_pack
    args = argv[1:]
    if hasattr(cor_pack, "PARTS"):
        return cor_pack.main(args + (["--fpga", FPGA] if args[0] == "pack-large" else []))
    cor_pack.IDCODE_XC7A50T = IDCODE
    pack = cor_pack.pack_large
    sig = inspect.signature(pack)

    def pack_100t(*a, **k):
        b = sig.bind(*a, **k)
        b.arguments["fpga"] = FPGA
        return pack(*b.args, **b.kwargs)
    cor_pack.pack_large = pack_100t
    return cor_pack.main(args)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
