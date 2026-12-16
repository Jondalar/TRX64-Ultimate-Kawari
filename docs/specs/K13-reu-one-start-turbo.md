# K13 — Turbo: one write to $DF01 starts one REU transfer, not two (port of TRX64-Ultimate PR #45)

**Status:** 🔨 built 2026-12-16 on `main`: TRX64-Ultimate's PR #45 (issue #43) taken with our paths; CI run 49905704728 green (turbo
bench with `reuexec`, Vivado: WNS +0.120 ns, 28,697 LUT); open: the board test (S3).
**Repo:** TRX64-Ultimate-Kawari: `cores/icepi/c64_top.v`, `designs/c64_kawari/sim/turbo/run.py` (`test_reuexec`),
`designs/c64_kawari/sim/turbo/t/reuexec.asm` (new), `PROVENANCE.md`, this spec, `TODO.md`.
**Number:** K13 (registry: the TODO table in `TODO.md`).
**Source (read only):** TRX64-Ultimate (GitHub) PR #45 by NebulaSleuth, commit 4070f777 (open there; its run failed on the builder, its
benches did not run). Sent by TRX64U-FW on 2026-12-16.

Open (one line, as in the TODO table): board test (S3)

## 1. Origin

TRX64-Ultimate issue #43: in turbo mode one CPU write to `$DF01` with the execute bit set starts two REU transfers, so one byte too many
is moved. TRX64U-FW reported that our core has the same code (2026-12-16); Alex: "den PR dann auch übernehmen".

## 2. The fault, in our code

- `c64_reu.v`: while `reu_cen` is low the REU takes a register write in every PHI2 high (`if (reu_we && phi2_h)`; `phi2_h` is
  `vicii.v`'s one-clock strobe in PHI2 high). `ST_DONE` clears `r_cmd[7]` as PHI2 rises and sets `r_cmd[4]`; `ST_IDLE` starts a transfer
  at `phi2_n` when `r_cmd[7]` is set and `r_cmd[4]` (no `$FF00` trigger), as the bench's command `$90` has.
- `c64_turbo.v`: a slow bus cycle ends at a PHI2 fall with `done_ok`, which is `cpu_rdy` for an access that is not posted.
- `c64_top.v`: `cpu_rdy` is low while `reu_dma_active`; the stage (`addr_a`, `we_a`, `dout_a`) holds the CPU's access until `st_ld`
  or `st_park`; after the transfer `c64_bus_arbiter.v` gives the bus back to that stage and decodes `reu_cen` from it.
- So a write to `$DF01` whose cycle meets BA going low (a badline) starts the transfer at that fall and is still in the stage after it:
  the REU takes it again in the next PHI2 high, execute is set again, and a second transfer runs with the registers a transfer without
  autoload leaves ("one byte, at the next addresses").

## 3. Design (PR #45 1:1)

- `c64_top.v`: `reu_wheld` is set at the first clock of a transfer when the turbo is on and the stage holds an access (`!st_park`), and
  cleared when the stage parks or loads another (`st_park`, `st_ld`), the turbo is off, or at `cpu_reset`. The REU's `reu_cen` is
  `reu_cen || reu_wheld`: the held access is not shown to the REU again.
- Bench `designs/c64_kawari/sim/turbo/run.py` `test_reuexec` with `t/reuexec.asm`: stashes of 8 bytes (command `$90`, no autoload)
  after d = 0..63 NOPs, the screen on; a stash whose C64 address does not end at `BUF + 8` is counted. 1 MHz (25 per delay), `idx 15`,
  `idx 9`, `idx 4` (100 per delay each) must count 0. The control (CTL = 1, 1 MHz, 2 per delay): the program writes the command twice
  itself, and all 128 have to be counted.
- Differs from PR #45: the paths (`designs/c64_basic` there, `designs/c64_kawari` here); the comment in `c64_top.v` says `phi2_h` is
  once per PHI2 high (PR #45: "every clock of PHI2 high") and names issue #43 as the source of the board figures; our REU instance has no
  look port (`pk_addr`), which the fix does not touch.

## 4. Checks

- **S0 (this Mac, 2026-12-16):** `reuexec.asm` assembles with the bench's flags (64tass `-C -a`) as CTL 0 and CTL 1; yosys reads
  `c64_top.v` with no implicit net. The bench itself needs the Verilator model (ghdl, not on this Mac): CI.
- **S1:** the turbo bench in CI (`[sims]`): PASS in run 49905704728, 2,896 s of its 3,600 (before: about 37 to 44 min); the run read
  `t/reuexec.asm` (the runner's record extended, as K3 records do).
- **S2:** the Vivado run (Hetzner, key `c64uk-d159b49ad42570ba`): WNS +0.120 ns, 28,697 LUT (88.03 %); before (d13ddfc): +0.009 ns,
  28,675 LUT. Done.
- **S3 (board, Alex):** as issue #43: turbo at `$D031 = $8F`, the screen on, REU fetches/stashes with a check of the byte after the
  buffer; with the fix no mismatch (issue #43: 94 to 171 of 60,000 without it). Open.

## 5. Open

- S3.

## 6. Status and history

- 2026-12-16: TRX64U-FW sent the fault and PR #45; read against our code (§2, the same chain); Alex: "den PR dann auch übernehmen". Ported
  with our paths, S0 on this Mac; pushed with K12, `[sims]` for the turbo bench.
- 2026-12-16: run 49905704728 (208478f) green: S1 (turbo PASS, 2,896 s), S2 (WNS +0.120 ns, 28,697 LUT), pre-release `uk-main-208478f7`.
