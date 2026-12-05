# K4 — the joystick ports' POT lines: paddles, a 1351, and the USB mouse as a 1351 (port of TRX64-Ultimate U29)

**Status:** 🔨 built 2026-12-03 on `main`: RTL, registers, pins, descriptor and the bench `pot` ported from TRX64-Ultimate's U29 (cda5365 and
D8 461db43); the local checks pass (§4). Run 47054882318 built the bitstream (28,784 LUT, WNS +0.126 ns) and pre-released
`uk-main-78a7a177`. U29 D9 taken 2026-12-05 (port 1's comparators not crossed, §2), and D10 (the USB mouse's Mouse Sensitivity defaults to 1, §2).
Board tests open (§5).
**Repo:** TRX64-Ultimate-Kawari: `cores/trx_sid/rtl/pot_port.v` (new), `trx_sid.v`, `c64_trx_sid.v`; `cores/icepi/c64_top.v`,
`c64_redip_sid.v`; `designs/c64_kawari/top.v`, `c64_core.v`, `trx_io.v`, `pins.xdc`, `build.tcl`, `sim/pot/`;
`software/trx64uk/gateware/c64_kawari.toml`, `software/trx64uk/base/desc.toml`; `ci/sims.txt`, `ci/sims.deps`; `PROVENANCE.md`.
**Number:** K4 (registry: the TODO table in `TODO.md`).
**Source (read only):** TRX64-Ultimate (GitHub) `main` cda34b53 (PR #17): U29's commits cda5365 (the build), 461db43 (D8), 5a95974 (D9,
branch `u29-d9`, PR #19) and 2bbb954 (D10, branch `mouse-sens`, PR #20); its spec `docs/specs/U29-pot-lines-1351.md` there holds the
decisions D1-D10 and the design.

Open (one line, as in the TODO table): board: USB mouse as 1351 (Alex), real 1351 / paddles (MultiCore's tester)

## 1. Origin and scope

The TRX64-Ultimate session, 2026-12-03: U29 merged, "Commits to take, in order: cda5365, d7bb3b0 (docs only), 461db43, 71bf4e9 (docs
only)". Alex: "Ja" to porting it as a K row. Until K4 trx64uk had no PADDLE pins: the SID's POT inputs came only from the USB pad's buttons,
so a paddle or a 1351 in a port read 0xFF, and `desc.toml`'s `[mouse]` named no register.

What U29 decided holds here unchanged (its D1-D9): MultiCore's `pot_port.v` (ours from TRX64-Ultimate, byte for byte, D3/D9), the SID's POT
counter one clock after `phi2_n` (D5), the registers at `trx_io` page 0 0x050-0x053 (D6), POT_PINS = 0x31 at every start by the descriptor's
`[[reset_write]]` (D7), the comparators not crossed (D9, 2026-12-05: `PADDLE_CMP[3:0]` = X1 Y1 X2 Y2; D8's cross was a misreading of
board readings taken while MultiCore's SID wrapper returned POT X for a $D41A read; MultiCore's tester read a real 1351 in both ports with
this order in its c128 and c64scpu, its T269 §5).

## 2. What changed against TRX64-Ultimate's commits

The two code commits, paths `designs/c64_basic` -> `designs/c64_kawari` and `software/trx64u` -> `software/trx64uk`; 19 hunks did not apply
on this tree's context and were put in by hand, with the same lines:

- `cores/trx_sid/rtl/pot_port.v`: byte-identical to TRX64-Ultimate 461db43. `trx_sid.v`: U29's hunks applied as they are (the POT block on
  `pot_stb`, `pot_dis`); this tree's `trx_sid.v` has no U13 look ports, which U29's diff leaves alone.
- `c64_top.v`, `c64_core.v`, `top.v`: the same ports, wires and instances at this tree's places (`top.v`'s `trx_io` instance has Kawari's
  `caps3` and the `kw_*` ports; no U13 look). `build.tcl` reads `pot_port.v` once more at the top for `pot_pins`, as U29.
- `pins.xdc`: `PADDLE_CMP[3:0]` E14 L6 N5 L4, `PADDLE_DIS` N22, `PADDLE_ADJ` AA20; none of the six balls was used in this design.
- `c64_kawari.toml`: the block `pot` (0x101A0050, four properties) as U29's, with this tree's line numbers. U29's other hunks there only
  moved TRX64-Ultimate's line numbers; this file's own `top.v:` and `trx_io.v:` citations were already wrong before K4 (`trx_io.v:304-316`
  for the identity bytes at :362-372) and are now set to this tree's lines (18 citations).
- `desc.toml`: `toml_a = "../gateware/c64_kawari.toml"`, `[[reset_write]] pot.pot_pins = 0x31`, `[mouse]` with `pot.pot_x1`, `pot.pot_y1`,
  `pot.pot_mode`, `interval_ms = 1`. The pinned SDK is 0.6.3 (U29: 0.6.2), which reads the same.
- `sim/pot/tb_pot.v`: the `trx_io` instance with this tree's ports (no `cap_tgl` / `eng_tgl` / `gap_tgl`, the `kw_*` ports tied off), the
  `trx_sid` instance without the look ports. `ci/sims.txt` tier 1 `pot` (300 s), `ci/sims.deps` as U29.
- Comments: the U29 spec path is `docs/specs/K4-pot-lines-1351.md` here; `trx64u.cor` -> `trx64uk.cor`; the U26 protopad sentence of
  `c64_top.v` left out (no U26 here).
- Not taken: TRX64-Ultimate's `TODO.md`, its U29 spec, d7bb3b0 and 71bf4e9 (docs only).
- U29 D9 (TRX64-Ultimate 5a95974, 2026-12-05): `pot_port.v` byte-identical to it again; the comment lines of `c64_core.v`, `top.v`,
  `pins.xdc`, and the bench (`tb_pot.v`'s board model, `run.sh`'s control `cross`, which now swaps to the crossed order) applied with the
  paths changed; `c64_top.v`'s hunk did not apply on this tree's context and was put in by hand (the same line). Not taken: its `TODO.md`,
  U29 spec and PROVENANCE row (ours changed to the same effect).
- U29 D10 (TRX64-Ultimate 2bbb954, 2026-12-05; Alex: "wird für alle C64 basierenden Cores auf 1 gesetzt als default", from MultiCore
  #146's tester: "1 is the ideal"): `software/trx64uk/base/menu.toml` declares "Mouse Sensitivity" itself (group input, 1 ... 16,
  default 1, `mouse.sens`), the same key and values as the base row, so a stored value is kept and the base adds no row of it. The
  same added and removed lines as 2bbb954; its header hunk did not apply on this file's context and was put in by hand. App only.

## 3. Design

As U29 §3: comparators through two flip-flops in `sys_clk` into `c64_core` `pot_cmp`; `pot_port` in `c64_top` (CIA 1 PA6 / PA7 select, the
USB pad's buttons, the generator for port 1 while POT_MODE b0); `trx_sid` exports the discharge phase; `pot_pins` in `top.v` (`cpu_clk`)
drives PADDLE_DIS / PADDLE_ADJ per phase from POT_PINS; registers `trx_io` page 0 0x050 POT_PINS, 0x051 POT_MODE, 0x052 POT_X1, 0x053 POT_Y1.

## 4. Checks (2026-12-03)

- Bench `sh designs/c64_kawari/sim/pot/run.sh` (iverilog): **56 checks PASS**; negative controls all caught: `strobe` 4 checks, `phase` 11,
  `ports` 7, `cross` 5, `pins` 11, `regs` 6 (the same counts as U29's).
- `ci/lint.sh bits:c64_kawari` (verilog syntax, `sims.txt`, `sims.red`) and `core:trx64uk` (reverse lint, `rtl_check` of the TOML A with the
  block `pot` against the RTL, `kw_image.py`) ok; `ci/lint.sh tree` ok but `code_hash` (tree-sitter is not installed here).
- yosys `read_verilog -sv -noautowire` of `c64_top.v`, `top.v`, `c64_core.v`, `trx_io.v`, `trx_sid.v`, `c64_trx_sid.v`, `pot_port.v`: no
  implicit net (a module with one undeclared net is refused the same way).
- Record 6 compiled with SDK 0.6.3's `descrec.py` (TOML B sizes, `menu.toml` + `desc.toml`): 66,949 bytes (66,929 before); `pot.*` resolve.
- Vivado (run 47054882318, 78a7a17, on Hetzner, 16 min): bitstream `c64uk-44abd1519565f591`, 28,784 LUT (88.3 %; +33 against K1
  D26's 28,751), WNS +0.126 ns (D26: +0.117), all timing constraints met; the core lane packed `trx64uk.cor`, the emulator tests passed,
  pre-release `uk-main-78a7a177` (`trx64uk.cor`, `trex_crt.u2a`).
- Bench `pot` in CI: run 47100057505 (68614b0, `[sims]`) "PASS (record taken)", 129 s.
- Not checked: the `SID_REDIP` build (not built by CI), the board.
- D9 (2026-12-05): bench `pot` (local) 56 checks PASS, the six controls caught (`cross` 5 checks, `ports` 7), as TRX64-Ultimate's.
- D10 (2026-12-05): SDK 0.6.3's menusim (`bin/menusim`, menu.toml and desc.toml as one description, keys F5, 6): F5 Input shows USB
  controller as joystick, Mouse sensitivity 1, Mouse acceleration, Map buttons; with the menu.toml before D10 the same rows with 8.
  `ci/lint.sh core:trx64uk` ok.
- D9 in CI: run 47512074583 (bd40711, `[sims]`) green on Hetzner: bitstream `c64uk-653ba26b988e3fe8`, 28,761 LUT, WNS +0.072 ns, all
  timing constraints met; bench `pot` PASS (130 s), the three of `ci/sims.red` reported; pre-release `uk-main-bd407119`.

## 5. Open

- Board, the USB mouse as a 1351 on port 1: Alex.
- Board, a real 1351 and paddles in both ports: MultiCore's tester passed a real 1351 in both ports with D9's order (c128, c64scpu,
  2026-12-05); not tried with this core; Alex has neither.

## 6. Status and history

- 2026-12-03: the TRX64-Ultimate session reports U29 merged (cda34b53) and the commits to take; Alex: "Ja" (K row). Ported and checked
  locally (§2, §4).
- 2026-12-03: run 47054882318 (78a7a17) green end to end on Hetzner: 28,784 LUT, WNS +0.126 ns (§4); pre-release `uk-main-78a7a177`.
  Not yet on the board.
- 2026-12-03: bench `pot` passed in CI (run 47100057505, §4).
- 2026-12-05: MultiCore reported D8 wrong (its T269 §5); TRX64-Ultimate reversed it as U29 D9 (5a95974, its run 47503219197 green) and asked
  us to take its commit rather than fix it apart. Taken (§2, §4); Alex: the sessions settle such timing among themselves.
- 2026-12-05: U29 D10, Mouse Sensitivity default 1 for every C64-based core (Alex, via MultiCore and confirmed here); TRX64-Ultimate
  2bbb954 (its run 47517815272 green) taken (§2, §4).
- 2026-12-05: D9's run 47512074583 green (§4); not yet on the board.
- 2026-12-05: D10's run 47520813346 (c14cec9) green, the bitstream from the cache; pre-release `uk-main-c14cec99` (`trx64uk.cor`
  99a371eb..., 3,632,546 bytes), sent to MultiCore for its pin. Not yet on the board.
