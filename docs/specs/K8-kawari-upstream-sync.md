# K8 — Kawari on upstream's main after v1.20 (b1ee5d7): our patch series rebased one by one

**Status:** ✅ done, board tests ok (Alex, 2026-12-27); built 2026-12-09 on `main` (no release, Alex): the 29 patches rebased onto Kawari's `main` b1ee5d7 (080102c); run
48405069964 green: bitstream `c64uk-9df5a7f148bc6f88` (28,700 LUT, 88.0 %; WNS +0.017 ns), the benches, pre-release `uk-main-080102ce`.
**Repo:** TRX64-Ultimate-Kawari: `cores/icepi/vicii-kawari/hdl` (`addressgen.v`, `colorreg.v`, `common.vh`, `hires_addressgen.v`,
`pixel_sequencer.v`, `registers_common.vi`, `registers_ram.vi`, `sprites.v`, `vicii.v`, `videoram.v`), `patches-b1ee5d7/` (new, in place of
`patches-v1.20/`), `PORT.md`; `cores/icepi/vicii_kawari.v`, `vicii_kawari.vh`, `ORIGIN.md` (comments); the bench
`designs/c64_kawari/sim/kw_eeprom/tb_kw_eeprom.v` (one check more); `ci/sims.red` (kw_eeprom off); `PROVENANCE.md`.
**Number:** K8 (registry: the TODO table in `TODO.md`).
**Source (read only):** github.com/randyrossi/vicii-kawari `main` b1ee5d705e8d9233fdaa4455e3b01d90f7f19b0d (2026-12-09); m1nl's fork
`main` (0ca04f4, nothing newer).

Open (one line, as in the TODO table): none

## 1. Origin

Randy Rossi to Alex, 2026-12-09: he adds more changes to 1.20 before a final release (enhanced sprite logic for his C64 game enhancement
projects, behaviour bug fixes) and suggests syncing to `main`. Alex, the same day: "Dann mach das doch mal schon.. ohne release, aber
nachziehen und patch für patch" (translated: "then do it now, without a release, but sync and patch by patch").

## 2. What upstream brings (`v1.20..b1ee5d7`, 22 commits, 11 of them in `hdl/`)

The table with every `hdl/` commit and its effect here: `cores/icepi/vicii-kawari/PORT.md`, "Upstream after v1.20". For this core:

- **Enhanced sprites** (e4bd4f2): a sprite can have three bitplanes, the two extra ones fetched from Kawari's video RAM on the sprite
  cycles; the pixel value 1-7 picks one of 8 entries of the extended palettes; registers $E0 (enable per sprite), $E1 and $E8-$EF (the
  planes' base per sprite), CAP_HI bit 1. Built here without a switch of its own: `common.vh` defines ENHANCED_SPRITES for HIRES_MODES and
  WITH_64K, both in our config. The enable bits fall when the extensions are locked again. Costs LUT and a 64 x 24 bit line RAM inside
  `sprites.v`; how much, the bitstream's report says (§5).
- **#45** (3f8381b): a CPU write into a colour or luma register through a port moves the port's pointer when its auto-increment is on.
  In v1.20, and here up to K8, it never moved (the flag rose on the tick the auto-increment block cleared it).
- **#49, 407ea64**: "V" restarts the unlock sequence; a lone "2" after a deactivate no longer unlocks again.
- **#36, 014f9d2**: CAP_LO's luma bit and bit order, the same as our patch 28 had; port 1 and 2 share one case (d9414f2); the DVI scaler's
  line buffer (a699a28, not built here).

## 3. How it was done

- The 29 patches (0001-0018 m1nl's, 0019-0029 ours) as commits on tag v1.20 (`git am` of `patches-v1.20/`, which gave our `hdl/` byte for
  byte), then `git rebase --onto b1ee5d7 v1.20`: one patch at a time, each conflict resolved in its own patch. Ten of them needed a
  resolution or a change; each one, with its reason: `PORT.md`, "K8: the rebase onto b1ee5d7". The ones that change behaviour here:
  - patch 27 (the host's write port): upstream's #45 sets the auto-increment in `write_ram`; ours keeps it to the CPU's writes
    (`if (from_cpu)`), so the EEPROM's registers pass and the host's writes still leave the pointer alone.
  - patch 28 (CAP_LO, the host's flags): upstream's #36 fix now turns on Kawari's own composite encoder (GEN_LUMA_CHROMA) for
    CONFIGURABLE_LUMAS; with HOST_LUMA_CHROMA it stays off (the A/V port encodes from the composite registers, as before).
  - patch 23 (declaration order): two more uses before the declaration, `lumacode_p1/p2` (v1.20) and `active_sprite2` (e4bd4f2). iverilog
    refused them; Vivado and verilator take them.
- The new series is `patches-b1ee5d7/`; `git am` of it on b1ee5d7 gives `hdl/` byte for byte.
- The version Kawari reports stays 1.20 (upstream's `build.sh` still sets MIN=20).

## 4. Checks (2026-12-09, this Mac)

| Check | Result |
|---|---|
| `git am` of `patches-b1ee5d7/` on b1ee5d7 | equals the rebased branch; `hdl/` byte for byte |
| `ci/lint.sh` (with `CODE_HASH_LIBS`) | all ok |
| yosys `hierarchy -check -top vicii_kawari; proc; check` | no errors, no implicit nets; driver warnings as before K8 (sprites.v's `integer n`) |
| verilator 5.052 `--lint-only -Wall`, top `vicii_kawari` | no errors, no WIDTH/MULTIDRIVEN/UNDRIVEN; +7 BLKSEQ, +5 PROCASSINIT (upstream's new code) |
| bench `kw_eeprom` (iverilog) | PASS, all checks; new: a CPU write through port 1 moves the pointer (#45), the host's writes do not |

Not run here: the benches on verilator (the whole core; CI), Vivado. No bench shows an enhanced sprite: Randy's test program
(`disks/util/tests/enhspr`) on the board is the test.

## 5. Open

- Randy's final 1.20 release: the series moves onto it the same way (a K8 history entry, or a new K number, Alex).

## 6. Status and history

- 2026-12-27: board (Alex): tested several times with Randy's programs, Impossible Mission Kawari played. Asked whether the open board
  points (enhanced sprites, #45, unlock) can be ticked off: "Alles ok, abhaken."
- 2026-12-09: Randy Rossi's note, Alex's go (§1). Series rebased onto b1ee5d7, checked locally (§4).
- 2026-12-09: pushed (080102c, `[sims]`). Run 48405069964 green. Vivado on Hetzner: `c64uk-9df5a7f148bc6f88`, 28,700 LUT (88.04 %; the
  last figure before, K4's, 28,784), WNS +0.017 ns after post-route `phys_opt_design` (K6's build +0.164 ns). Benches: 10 ran (the others
  cached PASS by their keys): `kw_eeprom` PASS in CI's iverilog (out of `ci/sims.red`), `turbo` 2575 s, `slot` 1553 s, `input`, `ultsys`,
  `steal`, `reu`, `uci_core` PASS; `pixlayer` and `hdmi_timing` FAIL, known red as before. Core, emulator test green; pre-release
  `uk-main-080102ce`.
