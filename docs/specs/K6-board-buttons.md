# K6 — the board's three buttons (UI_BUTTON[2:0]): left and middle open the menu, right resets (port of TRX64U-MultiCore T195)

**Status:** 🔨 built 2026-12-06 on `main`: MultiCore's T195 host change taken 1:1 into `designs/c64_kawari`; CI run 47684539183 (fae756c)
green: bench `ui_buttons` PASS, the new key `c64uk-778beda1d4d81465` built on Hetzner (WNS +0.164 ns), pre-release `uk-main-fae756cd`.
Released in v0.3.0 (2026-12-07). Board test open (§5). TRX64-Ultimate took it as its U33 (PR #24, in its integration).
**Repo:** TRX64-Ultimate-Kawari: `designs/c64_kawari/ui_buttons.v` (new), `top.v`, `ultimate_sys.vhd`, `pins.xdc`, `build.tcl`;
bench `designs/c64_kawari/sim/tb_ui_buttons.v` and `sim/ui_buttons/run.sh` (new), `ci/sims.txt`, `ci/sims.deps`; `PROVENANCE.md`,
`docs/gap-audit-gideon-app.md`.
**Number:** K6 (registry: the TODO table in `TODO.md`).
**Source (read only):** TRX64U-MultiCore `origin/main`, its spec `docs/specs/done/T195-board-buttons.md` (DONE 2026-11-15): `host/ui_buttons.v`,
`host/sim/tb_ui_buttons.v`, `host/sim/ui_buttons/run.sh`, and the T195 lines of `host/top.v`, `host/ultimate_sys.vhd`, `host/pins.xdc`,
`host/build.tcl`. Its history is squashed (snapshot 2fd95fc63), so the files are the source, not commits.

Open (one line, as in the TODO table): board: a button on the header (needs a cable)

## 1. Origin

TRX64U-MultiCore issue 265 (a tester, MultiCore 0.3.0 RC 3, 2026-12-06): in trx64uk the T195 Menu and Reset buttons do nothing. In the
code: `designs/c64_kawari/top.v`, `pins.xdc` and `ultimate_sys.vhd` had no `UI_BUTTON`; the pins were only in Gideon's
`constraints/c64u.xdc:452-454` (pins) and `:515-517` (PULLUP), which no build reads. A press reached nothing; the rocker works through the
ESP32 (`wifi_event` 0x81-0x83 in `ultimate_sys.vhd`). TRX64-Ultimate has the same gap (its session, `designs/c64_basic`, main c82cc631).

Alex, 2026-12-06: "Du machst ihn und FW übernimmt" (translated: "you build it and TRX64-Ultimate takes it over"); the same day, in the
TRX64-Ultimate session, decided: T195 comes into trx64u, Kawari ports it first, TRX64-Ultimate takes the files 1:1 afterwards (as K5 took U31).

## 2. Decisions

MultiCore T195's D2 and D3 hold here as written there:

- **Left and middle = Menu** (ITU button 1, bit 6, the rocker's Menu path; the app opens the core menu on its rising edge). Never a
  cartridge freezer, even with an Action Replay loaded.
- **Right = Reset**, as a level: `c64_reset_n` is low as long as the button is held (`c64_reset_req` to `top.v`'s C64 reset, the rocker's
  Reset path). ITU button 2 (bit 7) carries it too: the boot ROM reads bit 7 at boot as "Lock" (`software/bootrom/bootrom.c:334`, Gideon's
  meaning), so the right button held at power-up locks the boot, as on Gideon's firmware.
- **Rocker Freeze moves from ITU button 2 (bit 7) to button 0 (bit 5)**, so bit 7 is the right button alone. Readers of the ITU button
  register in this repository: `bootrom.c:334` (bit 7); the app is linked from MultiCore's base (SDK 0.6.3, c76404e7), whose
  `coreapp/src/hw.cc:593-594` reads bit 6 only (the menu edge) and `:482` only in the `ROCKER_INJECT_MENU_MS` test hook. Nothing reads
  bit 5, so the move needs no software change.
- **Debounce 20 ms** on press and release (`ui_buttons.v`: 2-FF synchroniser into `cpu_clk`, per button a 5-bit count of the 1 ms ticks
  the level differs).

## 3. What was taken, and what not

Taken byte for byte (a two-line header added: the SPDX line, and the line naming the source and that "T195" means MultiCore's):
`ui_buttons.v`, `sim/tb_ui_buttons.v`.

Taken with this design's names:

- `ultimate_sys.vhd`: MultiCore's port `ui_btn` (its comment unchanged), its rocker comment, `buttons(0..2)` and the `c64_reset_n` line
  exactly as there. The rocker Freeze move (bit 7 to bit 5) is the `buttons(0)` and `buttons(2)` lines; `buttons(1)` and `c64_reset_n` are
  the pins.
- **Adapted:** MultiCore's ultimate_sys gives its 1 ms tick out for its drive in layer 2 (`tick_1kHz_o`, `top.v` `drv_t1k`). Here the drive is
  inside `ultimate_sys` and no tick went out, so `ultimate_sys.vhd` gets MultiCore's port `tick_1kHz_o` (`tick_1kHz_o <= tick_1kHz;`,
  the same name and line as there) and `top.v` wires it as `ult_t1k`.
- `top.v`: the port `UI_BUTTON` (MultiCore's line), `ui_btn`, `ult_t1k`, `.ui_btn(ui_btn), .tick_1kHz_o(ult_t1k)` on `ult`, the instance
  `ui_buttons ubtn` (cpu_clk, the clock of `ultimate_sys`).
- `pins.xdc`: MultiCore's five lines and comment (P17 / R18 / N18, LVCMOS33, PULLUP), after the ESP32 UART as there.
- `build.tcl`: `ui_buttons.v` on the `read_verilog` line of `bling_io.v` and `case_leds.v`, as there.
- `sim/ui_buttons/run.sh`: MultiCore's with this design's paths (the root four levels up) and the tick wire's name; it also greps the
  `tick_1kHz_o` lines. Bench `ui_buttons` in `ci/sims.txt` (tier 1, 300 s) and `ci/sims.deps`.

Not taken: `host/layers.txt` and `contract/host_pin.txt` (MultiCore's DFX host and its contract; this design is one bitstream), the copies
into MultiCore's large cores, its `tools/check_large_copies.py`.

## 4. Checks (2026-12-06, this Mac, Icarus Verilog from Homebrew)

| Check | Result |
|---|---|
| `sh designs/c64_kawari/sim/ui_buttons/run.sh` | `PASS tb_ui_buttons errors=0`, `PASS c64_kawari_ui_buttons` |
| The same in a copy with only the files of the `ui_buttons` line of `ci/sims.deps` | PASS (the line is complete) |
| M1 `DEB_MS = 10` | fails |
| M2 a bounce does not restart the count | fails |
| M3 a release never follows | fails |
| M4 the right button not on `c64_reset_n` | fails |
| M5 no PULLUP in `pins.xdc` | fails |
| M6 the rocker Freeze not on bit 5 | fails |
| M7 `ui_btn` not into `ultimate_sys` | fails |
| `ci/lint.sh` | all ok |
| `iverilog -Wimplicit` on `top.v` | no implicit net from K6 (`ui_btn`, `ult_t1k` declared before use) |

The mutants are not in CI (MultiCore's T195 has none either); the script that ran them is described here: each mutant on a fresh copy of
the deps-only files, the bench run, the result read. Alex, 2026-12-06, after this: "Kein Mutation testing außer bei persistenz !!!"
(translated: no mutation testing except for persistence), so later changes of this kind get the bench alone. The wiring half of the bench is grep on the files, as MultiCore's: it proves the text,
not the routing. GHDL is not on this Mac: `ultimate_sys.vhd` is first compiled by CI's VHDL benches and by Vivado.

## 5. Open

- Board (S4 of T195): with a button on the header, right = reset to READY, left and middle = core menu (never a freezer), the rocker still
  works, right held at power-up = boot Lock. Needs a button cable (Alex has none, T195 S4); a tester with one.

## 6. Status and history

- 2026-12-06: MultiCore issue 265; TRX64-Ultimate confirmed the same gap; Alex decided the order (Kawari first, TRX64-Ultimate takes it).
  Built and checked locally (§4).
- 2026-12-06: run 47684539183 (fae756c, `[sims]`) green. Vivado on Hetzner: `c64uk-778beda1d4d81465` in 13m31s, WNS +0.164 ns (pass 1,
  ExtraTimingOpt), bitstream written (every port has its LOC). Benches: 25 of 43 ran; `ui_buttons`, `ultsys`, `dma_bus`, `eth`, `input` and
  the rest PASS, the three known red as before (`kw_eeprom`, `hdmi_timing`, `pixlayer`). Why 25: the new files in `designs/c64_kawari/` and
  `designs/c64_kawari/sim/` change the listing of directories that the recorded benches list (iverilog `-y`; `ci/simreads.c` `@<dir>`), so
  their keys moved without their code changing; `scaler`, `turbo`, `slot`, `text_geom` and `pixlayer` alone took about 2.7 hours.
  Pre-release `uk-main-fae756cd`. TRX64-Ultimate took K6 as its U33 (branch `u33-board-buttons`, 4db2511).
- 2026-12-07: Alex: release (semver, a feature): v0.3.0 carries K6 (tag run 47916352605 green, the bitstream `c64uk-778beda1d4d81465`);
  TRX64-Ultimate's U33 is in its integration (PR #24, merged) and released there.
