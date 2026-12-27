# K16 — both FPGA parts (XC7A50T and XC7A100T), Vivado on Hetzner by default

**Status:** 🔨 built 2026-12-27 on branch `k16-both-parts`, run 52189117104 green with both `.cor` files; not on `main`.
**Repo:** TRX64-Ultimate-Kawari (`ci/`, `ci/ephemeral/`, `.github/workflows`, `software/trx64uk/pack_cor.sh`, `tools/release_trx64uk.sh`).
**Number:** K16 (registry: the TODO table in `TODO.md`). **Decided by:** [ADR-0072](../adr/0072-both-fpga-parts.md).

Open (one line, as in the TODO table): 100T: board test; merge (Alex); registry pin for two files (§4)

## 1. Origin

Alex, 2026-12-27, to the MultiCore session, which passed it on: *"ok. FW und Kawari sind auch wieder da/online. Also, Umstellen auf Hetzner,
100T vorbereiten bitte"*; and: no builder activity from now on.

## 2. Decisions

- **D1: Hetzner is the default.** `VIVADO_HOST` has been `hetzner` since 2026-12-01 ([K2](K2-vivado-hetzner-switch.md)). What still fell back to
  the builder was a missing or a mistyped value (`matrix.yml`, `ci/order.py`, the keeper in `pipeline.yml`, the switch workflow's preselection).
  All of these now mean Hetzner. The builder builds only when `VIVADO_HOST` says `builder`.
- **D2: one commit, two bitstreams, one release.** `trx64uk.cor` (XC7A50T, IDCODE 0362c093) and `trx64uk_100T.cor` (XC7A100T, 03631093), the
  form of the core repositories (MultiCore T53). On the card the name is always `trx64uk.cor`; the host refuses the other part's file.
- **D3: always both.** Every change of the gateware builds both parts, one server, the XC7A50T first. This replaces the old stage `ue2` (only on
  request, for tags and `release/*`), which no pipeline ran any more.
- **D4: a failed part does not cost the other one.** The finished bitstream is published; the run is red at the bitstream lane, which misses the
  other entry. So there is a pre-release with both `.cor` files or none.

## 3. Design

- **Entries.** `ci/keys.sh` prints `c64uk-<key>` and `c64uk_100t-<key>`. The key's text holds the part, `ci/` is not in it: the XC7A50T's key stays
  `c64uk-6bcb2645469bf472`, nothing is built again for it.
- **Gateware.** No source changes. `build.tcl` already takes the part (`TRX_PART`) and sets `FPGA_TYPE` 3 for the XC7A100T (capability bits 29:28).
  There is no MIG project in the build (the DDR2 controller is ours). The one placement constraint, `pb_c64mem`, names clock regions
  (X0Y0:X0Y2, X1Y1:X1Y2), which both parts have. T53 found the pins of the package the same on both parts.
- **Build.** `ci/bitstream.sh c64u_100t` writes to `build_100t/`, every file name with `_100t`. `ci/ephemeral/vivado_build.sh OUT ENTRY...` builds
  the missing entries. `ci/publish_bits.py` also compares the IDCODE in each bitstream with its entry's part.
- **Package.** `pack_cor.sh --fpga xc7a100t` packs through `tools/cor_part.py` (from `trx64-mc/c64scpu`), because SDK 0.7.5's packer knows the
  XC7A50T only. `cor_part.py same-core` requires both files to be equal but for the bitstream (record 5) and what the manifest says about it. The
  emulator runs the XC7A50T's file; the other one holds the same app.
- **Release.** `ci/prerelease.sh` and `tools/release_trx64uk.sh` need both files; `manifest.json` has `bitstream_100t`.

## 4. Open

- A board test of the XC7A100T. Timing is met; no board has run it, and the emulator ran the XC7A50T's file only.
- **The registry pin.** `registry.yml` calls the registry's workflow at 2a65fdb, which is older than its support for two files (their #118). Before
  the next release the pin has to move, and the repository's allowed actions with it (K10 §2). That is a repository setting: Alex decides.
  The first commit that takes both files is 7f5718379e6a396ea02e1c0575c48f5a33a84e06; its inputs and the actions it uses are those of 2a65fdb, so
  the allowed actions need this one entry more.
- Host 0.4.0 is the first host for the XC7A100T.

## 5. Status and history

- **2026-12-28:** run 52189117104 (bc98c73) green on a Hetzner server; Vivado's job took 12 min 34 s and built the XC7A100T only (the XC7A50T's entry was
  released already). `c64uk_100t-8bcab44c0ff02501`: WNS +0.191 ns, WHS +0.051 ns, first pass; 28,923 LUT of 63,400 (45.6 %), 26,659 registers,
  73.5 of 135 block RAM tiles, 38 DSP; the bitstream is 3,145,610 bytes and ends below the application's address 0x3C0000 (3,932,160).
  `trx64uk_100T.cor`: 5,009,091 bytes, the same core as `trx64uk.cor` (`same-core`).
- **2026-12-27:** built. `ci/lint.sh tree`, `ci/test_builds.py` (both parts, a missing part, the wrong part's bitstream, two different cores) and
  `ci/ephemeral/test_dryrun.sh` pass. Local pack trial with the released XC7A50T bitstream, and with a copy whose IDCODE was rewritten for the
  XC7A100T (a trial of the packing only, it runs nowhere): both `.cor` pass the SDK's check, `same-core` holds, and the XC7A50T's bitstream is
  refused for `--fpga xc7a100t`.
