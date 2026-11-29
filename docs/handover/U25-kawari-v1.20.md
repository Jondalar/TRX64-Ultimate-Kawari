# U25 — The VIC-II Kawari of our C64 core on upstream v1.20, and its extensions on the C64U

**Status:** SPEC, 2026-11-29. D1-D3 decided (B becomes a second core, waits); Q4-Q6 open for B; nothing built.
**Repo:** TRX64-Ultimate: `cores/icepi/vicii-kawari/hdl`, `cores/icepi/vicii_kawari.v` and `.vh`, `cores/icepi/c64_top.v`, the picture path
behind `pix_color`/`pix_x`/`pix_y` (`designs/c64_basic/c64_core.v`, the host's scaler, U23's analogue output), trx64u's settings.
**Origin:** Alex, 2026-11-29: "Update Kawari VIC II auf den neuesten Stand", https://github.com/randyrossi/vicii-kawari/releases/tag/v1.20,
"ice-pi-zero 64"; on the question "(a) only the code to upstream, without the extensions, or (b) the extensions on the C64U": "a) und b)".

## 1. Where we are (read 2026-11-29)

- **Our copy is m1nl's fork, not Randy's line.** `PROVENANCE.md` and `cores/icepi/ORIGIN.md` name `ca8c43dc` (2026-05-19). That commit is on
  `m1nl/vicii-kawari` main: Randy's `dbdc3d9` (2025-09-17, which already holds v1.19 plus 3 commits) plus 16 commits of m1nl for the
  icepi-zero (a phi2 clock enable, `HAVE_SYNC_MODULE` without `EFINIX`, custom RAS/CAS timing `RAS_CAS_CUSTOM`/`RAS_CAS_IGNORE_NEGEDGE`, a
  stall input, `rst_req`, the DVI reset and scaler timing, `config.vh` outside `common.vh`). m1nl's main is now `0ca04f4` (2026-10-06, two
  more: LUTRAM inference in the scaler, registered scaler multipliers `scaler_mul_*.v`); icepi-zero-c64 pins `0ca04f4`. m1nl has not merged
  anything of Randy's after `dbdc3d9`.
- **Our own edits on `ca8c43dc`:** `vicii.v` (25 lines differ), `sprites.v` (16), `registers_scaled.v` (299), and the wrapper
  `cores/icepi/vicii_kawari.v` (state bus, snapshot ports, posted register write `fw_*`, `standard_sw`).
- **What we build:** `cores/icepi/vicii_kawari.vh` sets `WITH_DVI`, `HAVE_SYNC_MODULE`, `PAL_27MHZ`, `NTSC_26MHZ`, the RAS/CAS timing and
  `MUX_ROW 2`, `CAS_GLITCH 9`; no `WITH_EXTENSIONS`, `WITH_RAM`, `HIRES_MODES`, `CONFIGURABLE_RGB`, `HAVE_EEPROM`, `HAVE_FLASH`. The picture
  leaves Kawari as a 4-bit colour index at the native dot rate (`pix_color`, `pix_x`, `pix_y`); Kawari's own DVI output is left open.
- **Budget (`c64_basic`, run 492, 2026-11-27, U23):** 28,495 of 32,600 LUT (87.4 %), 64 of 75 block RAM tiles (11 left), 34 DSP; WNS
  +0.031 ns at run 488.

## 2. What v1.20 is

- Tag `v1.20` = `64bd988` (2026-11-26) on Randy's main: `dbdc3d9` plus 32 commits (rrossi 24, ssd250 8). The release page calls it
  "PRELIMINARY ... It is suggested to continue using v1.19 until this v1.20 is officially released."
- **Changes that reach our configuration (no extensions):**
  1. `5152fbb` "Assert ado one tick early": `cycles.v`, `matrix.v` and `sprites.v` move from `phi_phase_start[1]` to `[0]`, `addressgen.v`
     latches the row address at `[1]` (`D4X_MUX_ROW_P 1`). The three modules and the address generator change together: sprite_mc is
     incremented one tick earlier, so an address generator that still latches at `[2]` would read the next sprite byte.
  2. `f13c243` "Remove everything related to spartan builds": `addressgen_spartan.v` is deleted (we build m1nl's version of it, with his
     RAS/CAS changes), `addressgen_efinix.v` becomes `addressgen.v`, `luma_rev3.bin` goes, and in `sprites.v` the non-Efinix sprite delay
     block (six pixel delays of `sprite_cur_pixel`, `sprite_mmc`, `sprite_pri`, `active_sprite`) is removed: only the Efinix arrangement
     stays, plus, since `32dde13`, a copy of the removed block under `SIMULATOR_BOARD`. Vivado builds the removed block today. Whether the
     Efinix arrangement gives the same picture under Vivado is not known; it is measured (§5 A4), not assumed.
  3. `98ad559` removes `CONFIGURABLE_TIMING` from the DVI/VGA sync modules (Kawari's own DVI output; ours is open).
  4. `18b5208` builds the composite sine table from block RAM, not LUTs (`comp_sync.v`; we do not set `GEN_LUMA_CHROMA`).
- **New features, all behind switches we do not set:** the extension registers (`WITH_EXTENSIONS`), video RAM in block RAM (`WITH_RAM`,
  32 KB or `WITH_64K`), `CONFIGURABLE_RGB` (18-bit RGB per colour), `CONFIGURABLE_LUMAS`, `HIRES_MODES` (80 columns and the other hires
  modes, X resolution 2x), sprite-to-background collisions in the hires modes (`d097baa`), the enhanced legacy multicolor mode (`5d096ec`),
  `WITH_MATH` (16-bit math registers), `WITH_BLITTER` (needs `HIRES_MODES`), `WITH_CPU_COPROC` (Arlet Ottens' 6502 in `cpu6502.v`, runs out
  of the extended video RAM; the template: "Requires WITH_EXTENSIONS, WITH_RAM and WITH_64K", about 850 LUT4 / 140 FF on Efinix), and
  `HAVE_EEPROM`/`HAVE_FLASH` for keeping the settings.
- **New test bench upstream:** a Verilator simulation compared frame by frame with VICE captures (`run_tests.sh`, `compare_screenshots.py`,
  `3f5a2a0`, `ac91de7`, `95ed201`).

### 2.1 What the extensions cost (measured 2026-11-29)

Out-of-context synthesis of v1.20's `vicii` alone (Vivado 2024.1, xc7a50tfgg484-1, `-flatten_hierarchy rebuilt`, the builder), with
`NEED_RGB` in every set so the picture logic is kept (upstream has no index output; ours is our patch). `WITH_DVI`, `GEN_LUMA_CHROMA`,
`HAVE_EEPROM`, `HAVE_FLASH` off; Kawari's DVI sync files and `registers_scaled.v` not read. Script and reports: `docs/handover/u25-measure/` in the Kawari core repository
(`ooc.tcl`, one `config.vh` per set).

| set | switches on top of the base | LUT | block RAM tiles | DSP |
|---|---|---|---|---|
| base | (what we build today, without DVI) | 1,752 | 1 | 0 |
| hires32 | `WITH_EXTENSIONS`, `WITH_RAM` (32 KB), `CONFIGURABLE_RGB`, `HIRES_MODES`, `HIRES_RESET` | 3,280 | 10 | 0 |
| blit32 | hires32 + `WITH_MATH`, `WITH_BLITTER` | 3,980 | 10 | 3 |
| nocpu64 | blit32 + `WITH_64K`, `CONFIGURABLE_LUMAS` | 4,556 | 16 | 3 |
| full (D2) | nocpu64 + `WITH_CPU_COPROC` | 5,044 | 16 | 3 |

In `full`: the video RAM 16 RAMB36 and 419 LUT of bank multiplexing, the co-processor 539 LUT, the registers (blitter, math, two
dividers) 1,679 + 334 LUT, Kawari's VGA line buffers 405 LUT (256 as LUTRAM; we would not use them, our picture path replaces them).

Added to `c64_basic` as run 492 built it (28,495 LUT = 87.4 %, 64 of 75 tiles, 34 DSP), as a first estimate (the synthesis of the whole
design differs): hires32 30,023 LUT (92.1 %), 73 tiles; blit32 30,723 (94.2 %), 73 tiles; nocpu64 31,299 (96.0 %), 79 tiles; full 31,787
(97.5 %), 79 tiles. 79 tiles do not exist on the XC7A50T (75); the LUT figures are past every figure this design has routed at (87.4 %).
**D2's full set does not fit the C64U without cuts**: at least 4 block RAM tiles and some 3,000-4,000 LUT have to come out elsewhere. The
Ultimate 64 Elite II build (xc7a100t, T53: 63,400 LUT, 135 tiles) has the room.

## 3. Scenarios

- S1 (a). The C64 core runs on Kawari v1.20's code with the picture, the bus timing and the snapshots of today: every existing bench, the
  VICE-capture comparison and the board show no difference against the current build.
- S2 (b). A C64 program that uses Kawari's extensions works on the C64U as on a Kawari board: the Kawari utility disk
  (`kawari_util_1.6.d64`) reads the variant and changes the settings, the demo disk (`kawari_demo_1.d64`) runs, 80 columns and the other
  hires modes are visible on HDMI and on the A/V port (U23), the RGB palette is programmable, the blitter, the math registers and the
  co-processor answer.
- S3 (b). A program that knows nothing of Kawari sees a 6569/6567: the extension registers stay hidden until the program unlocks them
  (to be read in the code, §5 B1), and nothing of the extensions changes timing, collisions or the picture of a legacy program.
- S4. The settings Kawari keeps in its EEPROM/flash survive a power cycle on the C64U too (§4 Q4).

## 4. Questions (Alex, one at a time)

- **D1 (Alex, 2026-11-29: "Nehmen 1.20"):** the tag `v1.20` (`64bd988`) now, although the release page calls it preliminary; when Randy
  publishes the final release, U25 moves to it.
- **D2 (Alex, 2026-11-29: "Naja lass mal schauen ob wir alles reinbekommen"):** the goal is everything: 64 KB video RAM (`WITH_64K`)
  and every extension of the template (`CONFIGURABLE_RGB`, `CONFIGURABLE_LUMAS`, `HIRES_MODES`, `WITH_MATH`, `WITH_BLITTER`,
  `WITH_CPU_COPROC`, the enhanced multicolor mode). Whether it fits is measured (§5 B2); where it does not, the cut (in Kawari or
  elsewhere in `c64_basic`) is decided with Alex before it is made.
- **D3 (Alex, 2026-11-29: "das reicht erstmal .. ich denke das wird ein 'fork' ohne ring usw ... also ein 2. Core, wie ein
  TRX64_Ultimate_Kawari oder so"):** the extensions (B) do not go into trx64u.cor: they become a second core, a fork of `c64_basic`
  without the ring and the other parts that make room (which parts: a later question), its own .cor (working name
  TRX64_Ultimate_Kawari). A (the code on v1.20, no extensions) stays in trx64u.cor. Part B waits; Q4-Q6 are asked when B starts.
- Q4. Persistence: Kawari writes its settings to an EEPROM or flash over SPI, which the C64U's core does not have. Options: our app keeps
  them (an SPI device of the wrapper that answers from a file on the SD), or the settings start from defaults at every power-up.
- Q5. The picture of the hires modes: Kawari's index stream doubles in X (640 per line) and the colours come from its palette registers.
  The scaler, the HDMI modes (U16) and the analogue output (U23) take a 4-bit index at the native rate today. Options: widen the stream
  (index plus a 2x pixel strobe, the palette in our layer), or take Kawari's RGB.
- Q6. MultiCore carries a copy too (`vendor/icepi/vicii-kawari`, `cores/c128/vicii_kawari_c128.v`). Does U25 hand them the result (their
  decision), or stays it ours alone?

## 5. Plan

**A, the code on v1.20 (S1).**
1. New base: m1nl's 18 commits (`dbdc3d9..0ca04f4`) moved onto `v1.20`, conflicts resolved by reading both sides; then our edits
   (`vicii.v`, `sprites.v`, `registers_scaled.v`; `registers_scaled.v` became mostly `registers_common.vi` upstream, so our 299 lines move
   there). Recorded as a patch series with the reason for each resolution.
2. The address generator: m1nl's RAS/CAS and phi2 changes go into `addressgen.v` (the old Spartan file is gone upstream), and `5152fbb`
   is taken whole (cycles, matrix, sprites and the row latch together) with `MUX_ROW` of `vicii_kawari.vh` set to what the generator then
   needs; or not at all. Not half.
3. The sprite delay: the non-Efinix arrangement stays selected for Vivado (our own define, the same code as upstream's `SIMULATOR_BOARD`
   block), unless A4 shows the Efinix arrangement gives the identical picture.
4. Tests: the existing benches (`designs/c64_basic/sim/*`, `ci/sims.txt`); a frame comparison of the old and the new Kawari in our
   simulation over sprite, priority, multicolor-split and badline test programs (VICE's testprogs), with a negative control (a one-pixel
   sprite delay change must fail); upstream's VICE-capture comparison run on our configuration where its harness allows. Board: Alex's
   photos of the same programs, old and new.
5. `PROVENANCE.md`, `cores/icepi/ORIGIN.md`, `LICENSING.md`, `THANKYOU.md`: Randy's `v1.20` (`64bd988`), m1nl's `0ca04f4`, our patches.

**B, the extensions (S2-S4), in a second core (D3).** After A is merged; the core's cut list first.
1. Read in the code how the extension registers are unlocked and what a legacy program can reach (S3); write it here.
2. The full set of D2 built (make the change, start the build, read the report): LUT, block RAM, WNS, per Kawari module and per
   `c64_basic` block; what does not fit needs a cut, decided with Alex (D2).
3. The picture path for the hires modes (Q5) in the host layer, HDMI and A/V.
4. The settings (Q4).
5. `cpu6502.v`: Arlet Ottens' licence text checked and recorded (`LICENSING.md`, `PROVENANCE.md`).
6. Board: the utility and demo disks, 80 columns on HDMI and A/V, palette, blitter, math, co-processor (S2); a legacy program set
   unchanged (S3); settings after a power cycle by Alex (S4).

## 6. Out

- Kawari's own DVI output, the composite generator (`GEN_LUMA_CHROMA`) and the board-specific Efinix files: we have our own HDMI and
  analogue outputs.
