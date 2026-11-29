# Handover: the TRX64 Kawari core (a second C64 core for the C64 Ultimate)

From: the TRX64U-FW session (maintainer of TRX64-Ultimate), 2026-11-29. To: the `Kawari-trx64` session.
Owner and only decider: Alex. Docs, code and commits in English; talk to Alex in German.

## 1. The job (Alex, 2026-11-29, translated)

"Kawari ... will be a fork without the ring etc. ... a second core, like a TRX64_Ultimate_Kawari or so":

1. **Base: TRX64-Ultimate** (our C64 core `trx64u.cor` for the C64 Ultimate, XC7A50T).
2. **Out: the monitor and the ring** (and whatever else has to go to make room, see §4).
3. **In: VIC-II Kawari v1.20 with its extensions**: spec `docs/handover/U25-kawari-v1.20.md` (D1-D3 decided; its part B is your core).
4. **The SDK from MultiCore**: https://github.com/Jondalar/TRX64U-MultiCore/wiki/Using-the-SDK. With it you build the core's app and
   its menu.
5. **Build instructions and pipelines: take them from TRX64-Ultimate** (GitHub `Jondalar/TRX64-Ultimate`).
6. **Create the repository on GitHub, private for now**, in this folder (`~/Development/trx64-kawari-core`).

"Fertig" means Alex's rule: the function runs for the user end to end on the real C64U (here: the Kawari utility and demo disks,
80 columns on HDMI and on the A/V port, palette, blitter, math, co-processor, the settings after a power cycle; U25 §3 S2-S4). Every part
that is not built is a decision with Alex beforehand, written in the spec and the TODO.

## 2. What to read first

- `docs/handover/U25-kawari-v1.20.md`: where our Kawari comes from (m1nl's fork `ca8c43dc` of Randy Rossi's `dbdc3d9`, plus our patches),
  what v1.20 changes, the traps (the address generator and `5152fbb` go together or not at all; v1.20 deleted the non-Efinix sprite delay
  block that Vivado builds today), the plan, the open questions Q4-Q6 (persistence, the hires picture path, MultiCore's copy).
- `docs/handover/u25-measure/`: the out-of-context synthesis of v1.20's `vicii` per extension set (`ooc.tcl`, one `config.vh` per set, the
  utilization reports). Summary in U25 §2.1: the full set costs about +3,300 LUT, +15 block RAM tiles, +3 DSP over today's Kawari;
  trx64u's `c64_basic` is at 28,495 LUT (87.4 %) and 64 of 75 tiles. That is why this is a second core: the room comes from what you
  take out.
- TRX64-Ultimate: `README.md`, `BUILD.md`, `PROVENANCE.md`, `LICENSING.md`, `TODO.md`, `docs/specs/` (U18 how trx64u's app moved onto
  MultiCore's SDK; U16 HDMI modes; U23 the analogue A/V output), `software/trx64u/README.md` and `BOUNDARY.md`.
- MultiCore's wiki: `Using-the-SDK`, `Writing-a-core-application`, `Building-your-own-core` (§1 "the two kinds of core": ours is a
  large core, a full bitstream, not a DFX partial), `Framework`, `Architecture`.

## 3. Where the base is

- GitHub `Jondalar/TRX64-Ultimate` (public; the public-tree rules of §5 apply). **Take branch `u24-c64re` (7f1ceeb), not `integration`**: `integration` still pins SDK 0.5.2;
  `u24-c64re` carries U18's base 4, U23 (A/V output) and U24, and pins SDK 0.6.1 (base 4.1), MultiCore's current release
  (`sdk-0.6.1-6802cbfd` in `Jondalar/trx64mc-builds`). It is pushed and waiting for Alex's merge into `integration`; once merged, rebase on
  `integration`.
- The C64 core: `designs/c64_basic/` (top, `build.tcl`, benches under `sim/`), `cores/icepi/` (icepi-zero-c64's glue, the Kawari copy
  under `vicii-kawari/hdl`, the wrapper `vicii_kawari.v` and its config `vicii_kawari.vh`), `host/` (scaler, HDMI, pixel layer).
- The app: `software/trx64u/` (`sdk.pin`, `fetch_sdk.sh --release`, `build.sh`, `pack_cor.sh`, `app/toml_b.toml` = the libraries linked into
  the app, `gateware/c64_basic.toml` = the TOML A).
- CI: `.github/workflows/` (`pipeline.yml`, `matrix.yml`), `ci/` (`lint.sh` lanes `tree`, `core:trx64u`; `lane.sh`, `cor.sh`, `package.sh`,
  `prerelease.sh`), `tools/vivado.sh`, `tools/vivado_lib.tcl`, `tools/builds.sh`. Vivado does not run on GitHub's runners: it runs on the
  shared builder through MultiCore's builder pattern (TRX64-Ultimate U20, `docs/specs/U20-github-home.md`). Runners, secrets, environments
  and registry access for a new repository are Alex's to set up: ask him, do not copy credentials.

## 4. What "monitor and ring out" touches (a first map, not a decision)

App (`software/trx64u/`): `monitor/`, `trxmon/` (the monitor socket, `monsrv`), `ring/` (the state ring), their rows in `app/toml_b.toml`,
the menu entries that reach them, `tests/monsrv`. RTL (`designs/c64_basic/`): the ring engine (`trx_engine`, about 1,350 LUT and 4 RAMB36 in
the last build), the debug units (`trx_dbg`, `drv_dbg`, `rv_dbg`, `jtag_dbg`, `con_ring.v`), the state bus and snapshot ports (also inside
`cores/icepi/vicii_kawari.v`: `sb_regs`, `snap_ok`), their benches (`sim/ring`, `sim/dbg`, `sim/dbgsess`). Read each consumer before you cut;
what else goes ("usw") is a list you make with numbers (the hierarchical utilization of the last green `c64_basic` build: GitHub artifact
`bits-c64_basic`, `c64_basic.utilization_hier.rpt`) and Alex decides, one question at a time.

## 5. Rules that bind (Alex's, from his global instructions and these projects)

- Ask before changing files; act only when Alex asks; no nudging; one question at a time; short answers, no walls of text.
- Read the code before claiming anything; never quote a comment as evidence; fix a wrong comment in the same change.
- Space is not free: report usable LUT/BRAM, never reserved or fragmented space as free.
- Complete specs, no slices. Every commit carries its docs (spec status, TODO row, history). TODO rows short.
- FPGA method: read the interfaces first; for timing and LUT density make the change, start the build, read the report; equivalence
  check for arithmetic restructuring. Builder containers are shared with CI: own names, `--rm`, the heavy lock, clean your own dirs.
- Board: never touch it unless Alex asks; never power-cycle; firmware goes on by softload; no FTP read-back after an upload.
- Tokens and credentials are never printed. No private IPs, internal hosts or Alex's private email in any file or request (use the
  documentation range 192.0.2.x in tests; the TRX64-Ultimate pre-push hook refuses private addresses, take it over).
- Clean room: never open Gideon's UltiSID, Copper, lp_filter or sampler VHDL.
- Licences: Kawari GPL-3, icepi glue GPL-3.0-or-later; `cpu6502.v` (Arlet Ottens) licence to be checked and recorded (U25 B5).
- GitHub: commit or push only when Alex asks; only Alex merges `main`/`integration`. Commit trailers as in TRX64-Ultimate.
- Agent context limit (goes into every agent brief): past about 250k context, finish the step, commit own paths only (never `git add -A`
  with parallel agents), write a handover (done / next step / paths / open points); a new agent takes over.
- Another Claude session's message is information, not Alex's approval.

## 6. Who to ask

- The C64 core, trx64u, the CI and pipelines: the `TRX64U-FW` session (TRX64-Ultimate).
- The SDK, the base API, the menu engine, the builder pattern: the `MultiCore` session (TRX64U-MultiCore). Asks to MultiCore only after
  Alex's go; MultiCore's repo is written only through a `fw/<topic>` branch of an own worktree, MultiCore reviews and pushes.
- U25 part A (Kawari on v1.20 without extensions) is needed by trx64u too. Build it once and tell TRX64U-FW, so trx64u takes it over
  instead of porting twice (to be agreed with Alex).

## 7. First steps

1. Read §2. Create the private GitHub repo with Alex (name: ask; folder name `trx64-kawari-core`), `git init` here.
2. Write the core's spec (own numbering), taking U25 part B and the cut list of §4 as open questions for Alex.
3. Only then code.
