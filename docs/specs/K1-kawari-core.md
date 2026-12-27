# K1 — trx64uk: the TRX64 Kawari core, a second C64 core for the C64 Ultimate with VIC-II Kawari v1.20 and its extensions

**Status:** BUILDING, 2026-12-02. Decided: D1-D26 (§2). Open: Q1-Q11 (§3) as far as §2 has not decided them, one at a time with Alex. Built: the repository (D1-D3), K1.1 the
rename, K1.2 in part (the entry `c64uk-<key>`, `ci/pkg.env`), K1.3's application part and its gateware cut (D7/D8; the build's numbers not
yet); K1.4 Kawari v1.20 with its extensions (on the board); K1.5 Kawari's picture (on the board); D20 the UDP streams out (benches and synthesis; Q10, Q11 open); K1.6
the settings: the gateware and the app (on the board); K1.8 all of Kawari's scope (D23, on the board)
and the 1581 (D24, its board test open). Board: Alex, 2026-12-27 (§5).
**Repo:** Jondalar/TRX64-Ultimate-Kawari (this one). Base: Jondalar/TRX64-Ultimate, branch `u24-c64re` (7f1ceeb, SDK 0.6.1; its fixes up
to 8438e6f taken over, SDK 0.6.2).
**Number:** K1 (registry: the TODO table in `TODO.md`; this repository counts K numbers, TRX64-Ultimate's U and T numbers stay theirs).
**Origin:** Alex, 2026-11-29 (TRX64-Ultimate U25 D3): *"ich denke das wird ein 'fork' ohne ring usw ... also ein 2. Core, wie ein
TRX64_Ultimate_Kawari oder so"*. The job as handed over: [docs/handover/HANDOVER.md](../handover/HANDOVER.md); the Kawari spec it builds on:
[docs/handover/U25-kawari-v1.20.md](../handover/U25-kawari-v1.20.md) (its D1-D3 bind here, its part B is this core).

## 1. Scenarios

- S1. `trx64uk.cor` is a large core (a full bitstream) of MultiCore's SDK, installed beside `trx64u.cor` on the same C64U: both start,
  neither refuses the other (identity, D6).
- S2-S4: U25 §3 S2 (the Kawari utility and demo disks, 80 columns and the other hires modes on HDMI and on the A/V port, palette, blitter,
  math, co-processor), S3 (a legacy program sees a 6569/6567), S4 (the settings survive a power cycle).
- S5. The CI of this repository builds and delivers `trx64uk.cor` as TRX64-Ultimate's CI delivers `trx64u.cor` (lint, benches, the
  bitstream from the builder, the core, the emulator test, the pre-release in the builds repository).

## 2. Decisions

- **D1 (Alex, 2026-11-29: "ja das passt"):** the repository is `Jondalar/TRX64-Ultimate-Kawari`; the folder `trx64-kawari-core`.
- **D2 (Alex, 2026-11-29: "frisch"):** no history of TRX64-Ultimate: the first commit (7ccd48d) is the tree of `u24-c64re` 7f1ceeb byte for
  byte (tree f4cfc2b). Changes from TRX64-Ultimate come over by hand, each with its origin commit in the message.
- **D3 (Alex, 2026-11-29: "Ne dann mach public. Ist ok."):** the repository is public, not private as the handover said. Reason: the
  pipeline's gates are GitHub environments with protection rules (`vivado`: a required reviewer; `bitstreams`: the builder's App as custom
  rule), which GitHub offers on a private repository only with Enterprise. The public-tree check (`.githooks/pre-push`,
  `tools/check_public_tree.py`) is active (`core.hooksPath .githooks`). GitHub Actions stay disabled until the workflows of K1.2 are in.
- **D4 (Alex, 2026-11-29: "Passt"):** the short name is `trx64uk`: `software/trx64uk/`, `trx64uk.cor`, the lane `core:trx64uk`, the design
  `designs/c64_kawari/` (lane `bits:c64_kawari`).
- **D5 (Alex, 2026-11-29: "bau die Workflows gerne um, so wie du es brauchst"):** the workflows are rebuilt for this repository;
  TRX64-Ultimate's are the template.
- **D6 (Alex, 2026-11-29: "warum nicht gleich die richtige ID ? Nicht so kompliziert"):** the core's identity: `.cor` id `trx64uk`,
  manifest name `TRX64UK` (`cor_pack.py --id/--name`, `desc.toml` `name`), title `TRX64 Kawari`. The ID block stays `TRX2`: MultiCore's base
  gives `api->c64`, the cartridge port and `api->trx` only to a bitstream whose ID block reads `TRX2` (wiki Writing-a-core-application §2,
  `appsvc.cc`), and each large core is checked against its own bitstream. Correction 2026-11-30 (the board's FTP listing; Alex: "Das hat
  doch seinen eigenen Folder schon"): the core has its own folder `/SD/cores/trx64uk/` with `trx64uk.cfg`, `roms/`, `saves/`, `configs/`,
  `apps/`, apart from trx64u's `/SD/cores/trx64u/`; nothing is shared. `desc.toml` `folder = "c64"` does not make them share a settings
  file (the base's `board_set_core` takes the core id); what it still does is not read here.
- **D7 (Alex, 2026-11-29: "monitor, trxmon, ring erstmal raus. Dann mal schauen was noch an 'platz' fehlen könnte."):** first cut:
  the monitor (app `monitor/`, `trxmon/`, the gateware's debug units) and the Timewarp ring (app `ring/`, the ring engine); what else goes
  (Q1) follows from the build reports after that cut and Kawari's extensions.
- **D8 (Alex, 2026-11-29, on whether the .C64RE dump and the save states go with the ring: "Alles raus, plain C64, die Ultimate UCI
  und Turbo nummer, Cart, REU, Kawari 1.2., Standard Laufwerks block mit 1541/81 bleiben drin"):** stays: the C64, the Ultimate's UCI, the
  turbo, the cartridge port and slot, the REU, Kawari v1.20, the drive block (1541, 1581). Goes besides D7: the .C64RE dump and the save
  states, the state bus and its restore path (CPU, CIAs, turbo), the snapshot/capture logic, the ring engine `trx_engine` and its write-log
  taps, the debug units `trx_dbg`, `drv_dbg` (the drive halt moves to the machine pause), `rv_dbg`, `jtag_dbg`, `con_ring`, the monitor's
  look unit; with them the base's `c64_go` start (the base then starts a program by typing), the JTAG board-test path, their benches.
  What D8 leaves open is asked one at a time (Q1).
- **D9 (superseded by D10) (Alex, 2026-11-29, on the SID question after D8: "bisschen convenience wäre schon gut .. orientiere dich am c64scpu core,
  halt ohne die 65x und dafür mit kawari 1.2"):** the feature set is that of MultiCore's `c64scpu` core (C64 with SuperCPU), without the
  65816, with Kawari v1.20; D8's list of what goes stands. The comparison c64scpu / trx64uk decides the rows D8 left open.
- **D10 (Alex, 2026-11-29, replaces D9 and D8's "stays" list: "Ein C64 Ultimate aber mit Kawari 1.2. Also das Gideon Programm soweit
  es geht + kawari. unser C64, Cart, Turbo, UCI, resid8, Sampler, 1541+1581, firlefanz wie swap joysticks, A/V out, etc + Kawari 1.2 volles
  programm wenn es geht. Wir haben Cores mit 95% auslastung, also nicht entmutigen lassen."):** the goal is the Ultimate's feature set as
  far as it goes plus Kawari v1.20 in full. Stays: our C64, cartridges, turbo, UCI, the 8-SID reDIP (resid8) with its mixer, the sampler,
  the A/V output and the Ultimate's other services (Ethernet, the UDP streams, USB, REU). Added: the 1581 beside the 1541 (today the drive
  block has the 1541 only; c64scpu takes Gideon's `mm_drive`), the joystick swap and the small conveniences c64scpu has. Goes: D8's list
  (monitor, ring, save states and .C64RE, state bus, snapshots, debug units, look unit, `c64_go`) and what only they use (the text layer).
  Room: a 95 % build is acceptable (MultiCore's cores route there). The UDP streams: replaced by D20.
- **D11 (Alex, 2026-11-29 evening: "Ziel wäre es einen kawari build herzustellen 'koste es was es wolle' ... also hier darfst du
  iterieren über nacht heute falls es nicht baut. Dann halt zu erstmal reSID8 auf resid 1 sid reduzieren, Sampler weg usw .."):** the goal
  of the night of 2026-11-29 is a Kawari v1.20 build with its extensions that routes; builds may be iterated without asking; where it does
  not fit, D10's features give way in this order: reSID8 down to one SID, the sampler, then further ones, each recorded here.
- **D12 (Alex, 2026-11-29: "Bitte ja", on removing designs/ddr2_test and designs/hdmi_test so a build is c64_kawari alone):**
  `designs/ddr2_test/` and `designs/hdmi_test/` go; `ci/bitstream.sh c64u` (every `designs/*/build.tcl`) builds `designs/c64_kawari`
  alone. The JTAG debug master `jtag_dbg.v`, whose last user was ddr2_test, goes with them.

- **D13 (Alex, 2026-11-30, on Q3: "EEPROM emulieren ja, aber die Settings im EEPROM in unsere Config"):** Kawari's EEPROM is emulated
  (HAVE_EEPROM's path, the utility's "S" works); its contents live in the core's config (`trx64uk.cfg` through the base's settings), not in a
  file of its own.
- **D14 (Alex, 2026-11-30: "das Utility UND unser Menu, gleiche Settings, lesen die Werte aus der Config"):** Kawari's utility and the core
  menu show and change the same settings; both read them from the config.
- **D15 (Alex, 2026-11-30, on Q4: "Bild umsetzen bitte ! ich will ja das advanced Kawari Bild haben"):** the host shows Kawari's picture
  as Kawari makes it: the hires modes at their full horizontal resolution and Kawari's own palette.

- **D16 (Alex, 2026-11-30: "Ja", on: the A/V port takes Kawari's luma, phase and amplitude settings):** `av_out` uses Kawari's
  CONFIGURABLE_LUMAS values (luma, phase, amplitude per colour) instead of its own tables, so Kawari's composite settings act on the A/V port.
- **D17 (Alex, 2026-11-30: "Alle 4", on the chip models):** all four of Kawari's chip models: 6567R8, 6569R3, 6567R56A, 6569R1
  (`common.vh` CHIP*, 0-3; bit 0 = PAL). The chip comes from the emulated EEPROM (D13), so the host's video standard (clock, scaler, HDMI
  mode, A/V) follows the chip, and the host carries the 6567R56A's line (64 cycles, 262 lines) through the scaler, HDMI and the A/V port.
- **D18 (Alex, 2026-11-30: "Ja", on Q9, "gesperrt" = Kawari shows nothing beyond the VIC-II):** while Kawari's extensions are unlocked
  (`extra_regs_activated`, "VIC2" into $D03F), $D02F-$D03F and their mirrors belong to Kawari, in turbo too (then a slow access); the turbo
  registers ($D030, $D031, $D0BC, $D07A/$D07B; `c64_turbo.v`) answer only while Kawari is locked and their own switch is on.
  Built 2026-12-02 (§5; it had no step and no TODO line until then).
- **D19 (Alex, 2026-11-30: "wie echte hardware"):** no reset of ours locks Kawari again: the unlock lasts until a program writes $D03F with
  bit 7 or the core starts again (`registers_common.vi`: neither the VIC's nor the CPU's reset clears `extra_regs_activated`; a real VIC-II
  has no reset pin).
- **D20 (Alex, 2026-11-30: "Kein UDP streaming, raus damit"):** the network streams go: the VIC, audio and debug streams over UDP
  (`udp_stream.v`, `udp_audio.v`, `stream_mux.v` as far as only the streams use it, their TOML A blocks), the menu's Streams page and its
  operations and states, `/v1/streams` as far as it is ours.
- **D21 (Alex, 2026-11-30: "Dann so wie du empfiehlst", on the still behind the freeze menu):** the still stays (`pix_layer.v`'s capture;
  without it the menu lies over black: the scaler blanks while the machine is paused) at one pixel per dot: in hires every second pixel,
  the background only. Its colours, and the freeze text's (`c64_text.v`, C64_PALETTE), come from Kawari's palette in the config once K1.6
  holds it (the app writes them as it writes the still palette today).
- **D22 (Alex, 2026-12-01, through TRX64U-FW: "Also am liebsten umschaltbar .. wenn der Builder voll ist oder ich Ruhe brauche im
  Arbeitszimmer, dann Hetzner"; "von Hand ist ok, aber halt so dass ich Laie das finde und verstehe"; "ein Server pro Repo"; here: "Ja
  darfst du. Leg los."):** the Vivado build switchable between the builder and a Hetzner server, by hand, as TRX64-Ultimate's U27
  (branch `u27-hetzner`): the switch workflow writes the repository variable `VIVADO_HOST`; a server stays up to minute 55 of its paid
  hour (then 1:55 ...); an hourly sweep. Supersedes K1.2's "Hetzner out" (D5) and K1.3's "they stay out" for this feature. Built as
  [K2](K2-vivado-hetzner-switch.md) (its own spec and TODO row, as TRX64-Ultimate keeps U27 apart).
- **D23 (Alex, 2026-12-01: "Ich fände es spannend das rauszufinden. Also lass mal versuchen 100% vom Kawari scope umzusetzen. Hat sonst
  niemand. Außer Randy in seinem fpga VIC Chip."):** all of Kawari v1.20's scope on this core, the 6567R56A's own host timing
  (64 x 262 through the scaler, HDMI and the A/V port) first among it; whether a monitor takes its ~61 Hz HDMI is found out on the board.
- **D25 (Alex, 2026-12-01: "KEINE nightly läufe !!! raus aus jedem Schedule und KEINE startet die bitte !"):** no workflow of this
  repository runs on a schedule: `nightly.yml` (was 02:00 daily) runs by hand only (workflow_dispatch; its `scratch/nightly/**` push
  trigger went too), and nobody starts it but Alex. Except the Hetzner sweep: Claude took its hourly schedule out too, Alex at once: "Bist
  du irre ? soll ich arm werden ?" (without it a server whose keeper died is billed until someone deletes it); it runs hourly again.
- **D24 (Alex, 2026-12-01: "1581 gleich mit. Nicht so viele Vivado Läufe. Die kosten Zeit (und Geld)"):** the 1581 (D10) is built in
  the same step as K1.8, so one Vivado run covers both (§4 K1.8).
- **D26 (Alex, 2026-12-02, after the board showed the picture shifted down with the window's bottom on top after a chip change and
  F8 "Restart core": "Lieber wäre mir aber, wenn ein "restart core" einen echten "cold boot" macht vom Verhalten her. Und ja bau das und
  dann build"):** (1) the scaler checks its frame lock at every VIC frame and aligns the HDMI frame again when the VIC's timing restarted
  under it (Kawari's RELOAD: a chip, the display flags, the factory settings; it moved the raster and the lock, taken once, stayed:
  `vic_scaler.v` `relock`); a chip change stays live, the monitor sees one irregular frame. (2) F8 "Restart core" is a cold boot: the
  library's `cold_start` hook (`c64core.cc`) takes Kawari's pending writes into the settings, then Kawari starts again from the settings
  as at power-on (`kwcfg.cc` `kw_cold_start`: the whole image, Kawari restarted, a chip Kawari's utility saved taken now) and drive A is
  reset whatever "Resets when C64 resets" says; the base's reload clears the 64 KiB, writes the ROMs and every setting as before. Kawari's
  video RAM and the REU keep their contents (no path clears them; on a power-on the video RAM is 0).

## 3. Questions (Alex, one at a time)

- Q1. The cut list: what goes besides the monitor and the ring (HANDOVER §4: `monitor/`, `trxmon/`, `ring/`, `trx_engine`, the debug units,
  the state bus and snapshot ports, their benches). A list with numbers from the hierarchical utilization of the last green `c64_basic`
  build; each cut is Alex's.
- Q2. ~~The identity~~: decided, D6.
- Q3. Persistence of Kawari's settings (U25 Q4).
- Q4. ~~The picture path of the hires modes (U25 Q5)~~: decided, D15 (option A, built as K1.5, §4; the text below is the question as
  asked). Read in v1.20 (2026-11-29): the hires modes leave Kawari as 4-bit indices at twice
  the X rate (`vicii.v` `pixel_color3` on `dot_rising[3]` and `[1]`, `raster.v` `hires_raster_x`), their colours in Kawari's `COLOR_REGS`.
  Our host takes one index per dot (`vic_scaler.v` ring, `av_out`, `pix_layer`, `udp_stream`): in hires every second pixel shows, in the
  default palette. Option A: a 2x path in the host (half-dot bit out of Kawari, the scaler's ring doubled, ~+4 RAMB36, Kawari's palette
  writes into `pal_ram`; estimated, not measured). Option B: Kawari's RGB (`NEED_RGB`, own timing; does not fit the index ring).
- Q5. MultiCore's Kawari copy (U25 Q6).
- Q6. U25 part A (Kawari v1.20 without extensions) is needed by trx64u too: built here first and handed to TRX64U-FW, or there first
  (HANDOVER §6).
- Q7. The inherited documents of TRX64-Ultimate (`docs/adr/`, `docs/specs/` U and T specs, `docs/todo/`, `docs/manual/`, the wiki copy):
  kept as the origin's record, or pruned to what this core uses.
- Q8. The CI's setup outside the tree (TRX64U-FW's answer, 2026-11-29, from TRX64-Ultimate U20 and MultiCore T261):
  - The builder: its served repositories are the `ROWS` table of `pull/config.py` in `TREX/trx64mc-builder`; the `fw` row (TRX64-Ultimate) is
    fixed to the lane `bits:c64_basic`, one entry `^c64u-[0-9a-f]{16}$`, the key code `pull/keycode-fw.txt`, the command
    `ci/bitstream.sh c64u`. This repository needs its own row (lane `bits:c64_kawari`, entry pattern, key code file, prefix, workflow path) and
    the builder's `SOURCES`: a change in MultiCore's builder repository, so MultiCore's, after Alex's go. Asked MultiCore on 2026-11-29 after
    Alex's go ("So. Jetzt kannst du Multicore kurz fragen."; before that: "Aktuell nein bitte. Warte einfach.").
  - MultiCore's answer (2026-11-29, read from `trx64mc-builder` main 545a5b6): a third row `kawari` in `pull/config.py` (env prefix `UK_`,
    release prefix `uk-`, entry `^(c64uk)-([0-9a-f]{16})$` — a name of its own, so the bit cache and the release tags are not shared with
    the `fw` row's `c64u-` entries —, lane `bits:c64_kawari`, at most one entry, mirror `mirror-kawari.git`, branch `main`, bit cache
    `bit-uk`, hand-over `trx64uk`, command `ci/bitstream.sh c64u`, key code list `keycode-uk.txt`, no imports), `SOURCES` gains `kawari`.
    More than the row: `pull/build.sh` knows two source repositories only and takes every `bits:*` lane as TRX64-Ultimate's (needs a
    repository-to-row map from `ROWS`); the builder's Gitea workflows `pull.yml`, `build.yml` pass only `FW_*` variables (need `UK_*`).
    Heavy lock: this repository's Vivado runs share slot 0 with TRX64-Ultimate's, one after the other (MultiCore keeps the other slot).
    MultiCore makes the change on Alex's go, after his current board test. Our side: `ci/keys.sh` names the entry `c64uk-<key>`, a
    `keycode-uk.txt` with the files the key is taken from, `pipeline.yml` in TRX64-Ultimate's form.
  - Alex's credentials: the `trx64-builder` App installed on this repository, the builder's `SRC_API_TOKEN` extended to it.
  - The builds repository stays `Jondalar/trx64mc-builds` (a separate one would be Alex's call); the tag prefix: no register exists, `fw-` is
    TRX64-Ultimate's; proposed `uk-` (MultiCore to avoid `uk-*` branch names there).
  - The repository's settings: environments `vivado` (required reviewer Alex), `bitstreams` (custom protection rule: the `trx64-builder` App),
    `builds` (refs `main` and `v*` tags, secret `BUILDS_TOKEN`); rulesets of `main` and the `v*` tags.
  - The images `ghcr.io/jondalar/trx64u-build`, `-sim`, `-emu` are pulled by digest; ghcr gives an anonymous pull token for all three
    (2026-11-29), so they are public and need no access grant.
- Q9. ~~The turbo and Kawari's extension registers~~: decided, D18 (built 2026-12-02, §5; the text below is the question as it was
  asked). (`cores/icepi/vicii-kawari/PORT.md`, open points 1 and 2): in turbo mode reads of
  $D02F-$D03F return $FF and posted writes there reach nothing (`c64_turbo.v`), so unlock, ports, blitter and math are unusable while the
  turbo runs; and the turbo answers every read of $D030, $D031, $D03C at normal speed too (`c64_turbo.v`, `c64_bus_arbiter.v`), which
  hides Kawari's math result bytes and VIDEO_MEM_2_LO, while a Kawari write to $D030 toggles the turbo's C128 mode when that is on.
- Q10. The base's streams after D20. MultiCore's base registers `stream.start`, `stream.stop`, `stream.start_to` and the nine `stream.*` states
  for every core (SDK 0.6.2 `netops.cc` `netops_register`, called by `ops_register_base`: "the streams are the board's, every core has them";
  contributor `net`, together with the WiFi and Ethernet operations). So they stay in what `trx64uk.cor` exports (`ops_trx64u.txt`, the emulator
  check compares both ways), `/v1/streams/<video|audio|debug>:start|stop` and the DMA service's (TCP 64) stream commands keep reaching them, and
  the SDK's 501 for an alias without an operation does not apply. A start with a destination still answers OK: it writes the header to
  0x10190000 (no region now, acked and dropped) and sets its bit in U64_ETHSTREAM_ENA (0x1010040F, page RAM only now), and no packet leaves. A
  start without a destination fails ("Set "Stream VIC to" first"): the setting is gone. To refuse it the base needs a switch (a core flag
  like `no_tone`, or a capability): MultiCore's SDK, asked of no one yet.
- Q11. The board tools that take the C64's picture from the UDP video stream: `tools/stream_shot.py` and its users `tests/t40_modes.py`,
  `tests/freeze_raster/freeze_raster.py`, `tests/cart/vice_testprogs.py` (`tests/run_vice_testprogs.sh`, its picture compare) get no picture
  from `c64_kawari` since D20: removed, or given another picture source (HDMI capture).

## 4. Plan

- **K1.1 The rename (D4), done 2026-11-29.** `software/trx64u` -> `software/trx64uk`, `designs/c64_basic` -> `designs/c64_kawari`, every reference in the
  build, the CI and the benches; `README.md`, `BUILD.md`, `INSTALL.md` describe this core. Identifiers inside the code (`lib_trx64u.cc`,
  `trx64u_ops`) keep their names: they name the inherited library, not the core.
- **K1.2 The CI (D5, Q8).** `ci/pkg.env` (this repository, its tag prefix), the lanes `bits:c64_kawari` and `core:trx64uk`, the artifacts,
  the pre-release of `trx64uk.cor`, the nightly benches. Out (D5, done 2026-11-29): `.gitea/workflows/` (TRX64-Ultimate runs its Gitea pipeline only by hand,
  for the Gideon line and the Gitea form of MultiCore's pin; this repository is GitHub only) and `ephemeral-a/b.yml` (the Hetzner Vivado
  experiments of U20 F, with the secrets `HCLOUD_TOKEN`, `RUNNER_REG_TOKEN`). Actions enabled once the builder serves the repository (Q8).
- **K1.3 The cut (Q1).** Monitor and ring out, then what Q1 decides; the benches that test the cut parts go with them. The application's
  part (086f358) and the gateware's part of D7/D8 are done (2026-11-29, §5); the room it made comes from the next build.
- **K1.4 Kawari v1.20 (U25 A, Q6), then its extensions (U25 B, D2 there).** Built in full, measured against the room K1.3 made.
- **K1.5 Kawari's picture (Q4, D15, D16; below)**, **K1.6 the settings (Q3; below: the gateware and the app built, not yet by the CI)**, **K1.7 the identity (D6), done 2026-11-29**.
- **K1.8 all of Kawari's scope (D23) and the 1581 (D24)**: below.
- **K1.9 Board** (Alex): U25 §5 B6 and S1; the board tests of K1.5, K1.6 and K1.8: ok (Alex, 2026-12-27); the 1581's is open.

### K1.5 Kawari's picture (D15, D16)

Kawari's pixel (`pixel_color3`) changes on `dot_rising[3]`, in the hires modes also on `[1]`; `hires_raster_x` counts on `[0]` and
`[2]` (`vicii.v`, `raster.v`). Our patch trx64uk 06 puts out its low bit (`pix_h`): `{pix_x, pix_h}` is the half pixel's address. A
low-resolution dot X lands in half pixels `{X,1}` and `{X+1,0}` with the same colour, so a block that reads the pairs from `{X0,1}` on
shows the old picture unchanged. Colours: Kawari's COLOR_REGS writes (`pal_w`, trx64uk 07) write copies in the host (`kw_pal.v`, reset
contents = `colors.bin`). Y/C: Kawari's composite registers (`luma_o`, trx64uk 08, HOST_LUMA_CHROMA).

| block | what it gets | block RAM / LUT / DSP (synthesis d868989 against 414f0a93; §5) | app | stays open |
|---|---|---|---|---|
| Kawari (patches 0024-0026) | `pix_h`, `pal_w`, `luma_o` out; COLOR_REGS in distributed RAM (was a RAMB36) | `vicii` 17 -> 16 RAMB36; 4,708 -> 4,811 LUT (COLOR_REGS 24 -> 48, 24 of them LUTRAM) | - | CAP_LO: K1.8 (patch 0028) |
| `vic_scaler.v` (HDMI) | ring 56 lines x 800 half pixels (`hires_raster_x` 193-992, was 64 x 512 dots); output pixel reads half pixel `2 hpx + (2 hacc >= hd)`; `kw_pal` | 4 RAMB36 -> 5 RAMB36 + 1 RAMB18 (+1.5 tiles); 220 -> 259 LUT | - | ring margin 14.28 -> 6.28 lines (worst: 720p50 Integer); 576p/480p showed 720 / 640 pixels for 800 half pixels (one in ten / five hires pixels dropped): K1.8 crops them instead |
| `av_out.v` (A/V) | no 2x path needed: it samples `pix` every clock; RGB from `kw_pal`; Y/C from `luma_o`: Y = 75 + (L - black level) x 51/16, chroma `sin(burst phase + P) x M(A)`, burst amplitude M(burst register) | 2 RAMB18 (the sine ROM, three reads) -> 0 (LUT ROM); 488 -> 711 LUT; DSP 10 -> 13 | - | the gains (51/16, the M table anchored at burst amplitude 12) are a model, not measured on a Kawari board; black (luma 8) under the reset black level 12 gives Y 62 below blank 75; white line, NTSC-50, lumacode: K1.8 |
| `pix_layer.v` still | 1x: one index per dot (the dot's last clock: in hires the odd half pixel) | 0 | decodes with the app's palette | 2x needs 108 KB a still for 64 KB slots (base and app format); Kawari's palette for the decode needs a read path (D14) |
| ~~`udp_stream.v`~~ | removed with the UDP streams (D20, §5 2026-11-30) | - | - | - |
| `c64_text.v` (freeze text) | the app's C64_PALETTE (`pal_ram.v`), unchanged | 0 | `c64_palette` (TOML) now colours only the freeze text | - |

The app: no register moved (TOML A comments only). Its palette choice no longer reached the HDMI or A/V picture; K1.6 removed it: a
palette is Kawari's (its settings, a `.vpl` into the running chip), and the still and the freeze text take its colours (D21). A palette a
program writes into Kawari without saving it is not the still's (the still decodes with the colours the app put into Kawari; no read
path of `kw_pal`).

### K1.6 the settings (D13, D14, D17, D21)

Kawari is built with HAVE_EEPROM: at each restart it reads its settings from an SPI EEPROM (`registers_eeprom.vi`: a warm-up pass, a
pass in reset that takes the chip model, a pass that writes every byte into its overlay registers, 4.2 ms each), and a register the C64
writes with the persist flag becomes one WRITE. `cores/icepi/kw_eeprom.v` answers those commands from a 1 KiB image in LUT RAM, in the
C64's clock before the machine pause's gate; the app reaches the image through `trx_io` page 9. Built: the gateware (patch 0027,
`kw_eeprom.v`, the wiring, the TOML A block `kawari_eeprom`, the bench `kw_eeprom`) and the app's part (`base/kwcfg.cc`, below; 2026-11-30;
on the board: Alex, 2026-12-27).

| part | built | detail |
|---|---|---|
| Kawari (patch 0027) | yes | m1nl 05's `rst_req` reaches `handle_persist`, which then never lifted `rst`: fixed, a request restarts the whole read. `chip` starts as the 6569R3. Host write port `hw_*` (one overlay register per toggle, VIC half, phase 8, not during the read). The colour/luma read-modify-write moves the CPU's port pointer only for a CPU write. Locks: SPI closed (no raw SPI: the utility's EEPROM editor and FLASH page do not work), extensions and persistence open; `cfg_reset` inactive; `standard_sw` unused (the chip is the image's). |
| the image | yes | address `{bank 2, register 8}`, bank = chip model (0 6567R8, 1 6569R3, 2 6567R56A, 3 6569R1) for registers 0x20 up, 0 below. Bank 0 only: 0x00-0x03 "VIC2", 0x04 DISPLAY_FLAGS, 0x06 DISPLAY_FLAGS2, 0x07 CFG_VERSION, 0x1F CHIP_MODEL. Per bank, the settings (98 bytes): 0x40-0x7F colours R, G, B (0-63; every fourth byte unused), 0x80 black level (0-63), 0x81 burst amplitude (0-15), 0xA0-0xAF luma (0-63), 0xB0-0xBF phase (0-255), 0xC0-0xCF amplitude (0-15). The registers pass also loads 0x20-0x22, 0x2B (co-processor), 0x85/0x86 (hires cursor), 0xD0-0xDF (extended palettes): the image must hold their reset values (0, 0, 1, 0; 0, 0; 0). Bytes 0x00-0x1F of banks 1-3 (96) are never addressed. Start contents (the bitstream): the utility's factory settings for a PAL start (`tools/kw_image.py` from `data.c`, luma_rev4). |
| `kw_eeprom.v` | yes | READ, WREN, WRITE (one byte), RDSR (never busy), WRDI; nothing else (Kawari sends nothing else with the SPI lock closed). One RAM port: Kawari's byte first, then the app's access, then the live push. |
| window, page 9 `0x101A9000` | yes | 0x000-0x3FF IMAGE rw; 0x400 STATUS r: b0 DIRTY (Kawari wrote the image), b1 BUSY (a RELOAD not taken yet, or Kawari in reset), b2 LIVE (a live push until Kawari took its last register), b5:4 CHIP (the chip Kawari runs); 0x401 WCOUNT r (+1 per byte Kawari wrote); 0x402 LIVE_LO rw, 0x403 LIVE_HI rw (the write starts the push or widens the running one); 0x404 CTRL w: b0 clear DIRTY, b1 RELOAD. A byte access takes the toggle handshake (~10 app clocks); it answers while the machine is paused. `IRQ_CAUSE` b1: Kawari wrote a byte. |
| start, RELOAD | yes | Kawari reads the image after configuration (the bitstream's) and at every restart. RELOAD restarts it through `c64_core.v`'s System Mode switch path (`trst`): the C64 stands while Kawari is in reset (warm-up and chip pass, 8.3 ms; `kw_hold` keeps the CPU's state, `turbo_inh` the turbo), then runs during the registers pass (4.2 ms; BUSY is already 0, live writes wait for it). No C64 reset. A RELOAD while the machine is paused waits until it runs. A System Mode switch and the core's clock reset (`sys_rst`) read the image too; the C64's reset does not (`c64_core.v` `vic_reset_req` 0, D19). |
| live path (D14) | yes | LIVE_LO..LIVE_HI of the running chip's bank, the settings bytes only, go from the image into Kawari's overlay registers through `hw_*`, one per PHI2 cycle: no C64 bus cycle, the CPU's port pointer stays. Kawari's write updates the host's copies (`kw_pal`, `luma_o`) as a CPU write does. While the machine is paused the push waits. |
| chip -> video standard (D17) | yes (app) | The gateware does not switch the clock by the chip: the app keeps System Mode and the image's chip in step (below), STATUS shows the chip Kawari runs. Without the app's part Kawari would run the image's chip (the 6569R3) whatever System Mode says (before K1.6 `standard_sw` followed System Mode). |
| 6567R56A (D17) | K1.8 | the host's third raster (§4 K1.8). |

The app (built 2026-11-30, `base/kwcfg.cc`; the design of 2b885ac changed where the base's code said so, marked "changed"):

- **Keys** (`trx64uk.cfg`, D13): `Kawari Chip` (list 6567R8, 6569R3, 6567R56A, 6569R1; default 6569R3), `Kawari Display Flags` (0-255,
  default 128), `Kawari Display Flags 2` (0-255, default 0), both hidden (bytes 0x04, 0x06, kept for the utility's round trip); per chip
  model six hidden texts of hex numbers, the chip's bank: `Kawari <chip> Colours 0-7` and `... Colours 8-15` (`RRGGBB` of 6 bits, eight
  words), `... Lumas`, `... Phases` (two digits, sixteen words), `... Amplitudes` (one digit, sixteen), `... Levels` (black level two
  digits, burst amplitude one); the empty text is the factory bank. Changed: the design's 395 keys (one per byte) do not fit the base:
  its `Settings` holds at most 340 settings (`settings.h` SETTINGS_MAX, a fixed define of the base archive, not a `[sizes]` key) and a
  `.cfg` of 16 KB (`settings.cc` load and write buffers: a larger file is not read at all). A library writes a text through
  `settings.set` (63 characters; `api->settings` has no text write). Record 6 now has 237 core settings (202 before; `DR_CSETS` 330) and
  5,958 values (8,192). Factory: `base/kw_factory.h`, the image's 1024 bytes, written by `tools/kw_image.py` with the `.mem` (one
  generator; `ci/lint.sh core:trx64uk` checks both).
- **Menu** (D14): F5 Video, a row Kawari opens the page with the groups Chip (`Kawari Chip`, the state `kawari.chip` "Running chip"),
  Colours (`Kawari Colour` 0-15 chooses the colour; Red, Green, Blue, Luma 0-63, Phase 0-255, Amplitude 0-15 of that colour) and
  Composite (Black level 0-63, Burst amplitude 0-15; "Factory settings", "Reload from settings"). Changed: the rows are the running
  chip's (ten rows, not 392); another chip's bank changes through the utility (its EEPROM_BANK register chooses), the texts
  (`settings.set`) or `kawari.factory`. A row change goes into the bank, the image byte, Kawari (LIVE_LO..LIVE_HI) and the text. The
  rows are stored as the values they show (`settings->set`, not an override): Load settings, Discard and the start run every live
  setting's operation, and only a row that differs from what it was set to is an edit; the banks' texts stand before the rows in
  `menu.toml`, so such a run takes the banks first.
- **Start** (the init hook, its first call; a call while the settings or the io group are not there yet waits for the next hook,
  operation or poll): the image from the keys (every byte), CTRL = RELOAD | clear DIRTY. Changed: no wait for BUSY in the hook (a
  RELOAD waits for the gate, a hook must not block); the service poll (`c64.service`, 20 ms) sees BUSY end and logs a CHIP other than
  the image's.
- **System Mode** (D17): the chip's bit 0 is the line format. A chip change puts the chip into the image first, then moves a System Mode
  of the other format to the one with the same colour encoding (PAL <-> PAL-60, NTSC <-> NTSC-50), stored and applied; a new System Mode
  of the other format gives the chip the format's default (6569R3, 6567R8) before the mode reaches the machine (`u64.fx_video` ->
  `kw_follow_mode`, only for a mode it has not seen: `fx_video` serves other rows too). At the start a chip stored in the `.cfg` wins
  (System Mode moves), a default chip gives way; CTRL+P / CTRL+N override System Mode and the chip for that start only.
- **Poll**: on DIRTY, WCOUNT counted until it stands 500 ms, then clear DIRTY, read the 3 + 4 x 98 settings bytes, and what differs
  from what the app wrote (not from the settings: a palette applied for this run stays out) goes into the texts, a text per changed
  part (`settings.set`, a file write each with Auto Save Config). A chip the utility wrote is stored and its byte goes back to the
  running chip; the next C64 reset (the init hook) or start takes it, as the board's next power-on does.
- **D21**: `u64cfg_show_palette` writes C64_PALETTE (freeze text), the HDMI overlay palette and the still's source from the running
  chip's colours as the image holds them (`c << 2 | c >> 4`): at the start, a chip change, a colour row, a bank change, a palette.
- **The old palette choice**: `Palette Definition` and its states `u64.palette`, `u64.palettes` are gone. A `.vpl`: "Apply palette"
  (`u64.apply_palette`) puts it into the running chip for this run (image and Kawari, not the settings); "Set as Kawari palette"
  (`u64.set_palette`) stores it as the running chip's colours. The command interface's palette (CONTROL 0x51-0x54) is the running
  chip's: read, set (for this run), reset (the settings' colours again).
- **Ops/states**: new `kawari.fx_chip`, `kawari.fx_flags`, `kawari.fx_bank`, `kawari.fx_select`, `kawari.fx_edit` (the keys' operations),
  `kawari.reload` (the image again from the settings, Kawari restarted), `kawari.factory` (`chip`: running, 6567R8, 6569R3, 6567R56A,
  6569R1); states `kawari.chip`, `kawari.dirty`; gone the states `u64.palette`, `u64.palettes` (`base/ops_trx64u.txt`).

K1.8 closed both points that stood here: the 6567R56A's host timing is built, and the co-processor's, hires cursor's and extended
palettes' registers are never persisted by Kawari itself (`registers_ram.vi` `write_ram` calls `persist_eeprom` for none of them), so
the image holds their reset values as on a real Kawari.

### K1.8 all of Kawari's scope (D23) and the 1581 (D24)

Read from the code (Kawari v1.20 + our patches: `cores/icepi/vicii-kawari/hdl`, `vicii_kawari.vh`; the host: `designs/c64_kawari`,
`cores/icepi/kw_eeprom.v`, `software/trx64uk/base`) and from Kawari's utility (`disks/util/config/menu.c`, `comped`, `rgbed`, `timeed`,
`include/kawari.h` of upstream `main`, read 2026-12-01). The chip's raster: 6569R1/R3 63 x 312, 6567R8 65 x 263, 6567R56A 64 x 262
(Kawari's `cycles.v`, `raster.v`); the host's family is System Mode's, the 6567R56A's when Kawari runs it with a 65-cycle System Mode
(`top.v` `r56_sys` from c64_core's `kw_chip_o`; the app keeps chip and System Mode in step, K1.6).

| feature (as the user or a program sees it) | Kawari v1.20 | ours before | ours now | file |
|---|---|---|---|---|
| 6567R56A, 64 x 262 | its own raster at the NTSC clock | the host on 65 x 263: HDMI frame and ring drift (the frame lock is taken once, `vic_scaler.v`), A/V sync from the 6567R8's layout | third raster family. HDMI rows 12-15 locked exactly to the R56A frame: 480p 800 x 524 (gear 5, 25.567 MHz, TMDS 127.8 MHz), 720p 1572 x 750 (gear 2, 71.907 MHz), 1080p 2096 x 1125 (gear 1, 143.814 MHz), 800 x 600 1024 x 655 (gear 3, 40.907 MHz); CDCE 13/4, 117/32, 117/32, 78/25; 60.99 Hz at NTSC, 61.06 Hz at PAL-60 (CEA's totals do not lock: the R56A frame is 2^12 x 131 dot4x clocks); the CEA VIC code and aspect stay. Scaler: window from line 30 (`Y0_56`), ring rows modulo 262. A/V: W 512, L 262, hsync 10-48, visible 90-502, equalising 266-286, broad 230 / 266-486 (Kawari's `comp_sync.v`, `equalization.v`, `serration.v` for the R56A); interlace while halted as on the even 6569 raster. The pixel layer's still (lines 30-261 + 0-7) and its A/V copy (centre clock 1184) | `tools/hdmi_modes.py`, `hdmi_modes.vh`, `vic_scaler.v`, `mode_req.v`, `av_out.v`, `pix_layer.v`, `top.v`, `c64_core.v`, `kwcfg.cc` (the log line "host runs it on 65 x 263" gone) |
| hires modes on HDMI 576p / 480p | every pixel on its own DVI | 720 / 640 output pixels for 800 half pixels: one hires pixel in ten (576p) / five (480p) dropped, at every scale | one output pixel per half pixel at every scale, the window cropped to the active width (`hm_geom` hx0: 576p shows dots 116-475 of the window's 96-495, 20 border dots a side; 480p dots 136-455, the 320 of the text area, no side border); Integer and Fit 2 lines a VIC line (576p 540 of 576 lines, 480p 480), Fill the active height. Why: 720 < 800, so every hires pixel can show only cropped; blending pairs would mix colours after the palette on the HDMI path | `hdmi_modes.py`, `vic_scaler.v` |
| palette, lumas, phases, amplitudes, black level, burst | configurable, persisted | K1.5 / K1.6 | unchanged | - |
| DISPLAY_FLAGS b0 raster lines | darker doubled lines (DVI/VGA) | no register (NEED_RGB only): read 0, a save persisted 0 | a register (patch 0028, `host_flags`), persisted; HDMI darkens the last output line of every VIC line (OR the app's Scanlines), not with b1, as Kawari's `half_bright` | patch 0028, `top.v` `kw_scan` |
| b1 native Y (15 kHz), b2 native X (1x width) | no line / pixel doubling on its VGA/DVI | no register | stored, read back, persisted; no meaning here: the A/V port is always 15 kHz, HDMI has no 15 kHz row and its width is the app's Scale; b1 turns raster lines off as on Kawari | patch 0028 |
| b3 CSYNC, b4 V polarity, b5 H polarity | its RGB header: composite or separate H/V sync, VGA polarities (the NEED_RGB sync outputs) | no register | stored, read back, persisted; no meaning: the A/V DIN has one sync pin (`AVID_SYNCn`), composite, SCART's negative polarity | patch 0028 |
| b6 external switch | read only | `~standard_sw` (tied 1: reads 0) | unchanged | - |
| b7 white line | luma 0x3B, no chroma, at the first visible dot of each line (`comp_sync.v` WHITE_BURST) | no register: a save persisted 0 | A/V Y/C: dot 90 of every visible line at luma 0x3B, no chroma; on by default (the image's 0x80, the utility's default) | patch 0028, `av_out.v` |
| DISPLAY_FLAGS2 b0 NTSC-50 | a PAL chip with NTSC colour (`comp_sync.v` colsel) | persisted, no effect | A/V: NTSC encoding with System Mode PAL (subcarrier 3.579545 MHz of 31.527778 MHz); System Mode NTSC-50 stays the other way | patch 0028, `av_out.v` |
| b1 PAL-60 | commented out upstream | - | none (System Mode PAL-60 is ours) | - |
| b2 lumacode | the luma lookup takes the LumaCode symbols, two a dot (LUMACODE) | not built | LUMACODE: Kawari's `luma_o` carries the symbols' lumas, the A/V port's Y follows; the utility offers it only on its REV_4LH board, a program sets the bit | patch 0028, `vicii_kawari.vh` |
| CAP_LO / CAP_HI | upstream's read case puts RGB at bit 7 and HIRES at bit 0, against `common.vh`'s CAP_*_BIT and the utility's masks (bit 0 RGB); config-luma 0 (`CONFIGURABLE_LUMA`, never defined) | the same: 0x2B read as RGB + DVI, composite not seen | bit n = CAP_*_BIT n: RGB 1 (the A/V port's RGB), DVI 1 (HDMI), COMP 1, CONFIG_RGB 1, CONFIG_LUMA 1, CONFIG_TIMING 0, PERSIST 1, HIRES 1: 0xDF; CAP_HI COPROC 1. The utility then offers raster lines, 15 kHz, 1x width, CSYNC, polarities (stored; meaning as above) and white line, NTSC-50 | patch 0028 (`registers_ram.vi`, `common.vh`, HOST_RGB / HOST_DVI) |
| persistence | magic, CFG_VERSION, chip, DISPLAY_FLAGS(2), colours, lumas, phases, amplitudes, black level, burst (`persist_eeprom` calls); never the co-processor, the hires cursor, the extended palettes | the same set; DISPLAY_FLAGS persisted as 0 | the same set, DISPLAY_FLAGS bit for bit (upstream swaps b4 / b5 in the persisted byte); config keys unchanged (`Kawari Display Flags`, `... 2`, the bank texts); a changed flags key restarts Kawari (`kw_fx_flags`, `kw_resync`) | patch 0028, `kwcfg.cc` |
| EEPROM bank select, chip from the image | yes | K1.6 | unchanged | - |
| the utility's EEPROM editor, flash page; HAVE_FLASH; timing editor (CONFIG_TIMING, `timeed` writes 0xD0-0xDF) | raw SPI; Kawari's bitstream update; its DVI/VGA timings | SPI locked | unchanged: no meaning (no physical EEPROM or flash behind Kawari, no Kawari DVI/VGA generator; 0xD0-0xDF are v1.20's extended palettes) | - |
| hires modes, 80 columns, extended palettes, blitter, math, co-processor, 64K video RAM, enhanced multicolour | yes | K1.4 / K1.5 | unchanged | - |
| 1581 | - (the C64U's drive, D10, D24) | the 1541 only (`c1541_drive`) | drive A is Gideon's `mm_drive` (1541 or 1581, the type follows the mounted image): below | below |

Cost (estimated from the constructs, not synthesized): Kawari patch 0028 ~+30 LUT (9 flag FFs, the read mux, LumaCode's two 16 x 2 tables
and the luma lookup's address mux); `av_out.v` ~+60 (three-way raster constants, the white line, the NTSC-50 increment); `vic_scaler.v`
~+15 (hx0, the third family's row and wrap); `mode_req.v` ~+10; `hdmi_modes.vh`'s tables ~+6 (`hm_geom` and `hm_align` read {scale,
mode}, six address bits, one LUT6 per output bit, so rows 12-15 add none; hx0 adds six bits); `pix_layer.v` ~+5. About +130 LUT, no block
RAM, no DSP. The pixel clock of the R56A rows (122.7-143.8 MHz) stays under the 151.86 MHz constraint (`pins.xdc` `hdmi_refclk`) and
the 60 Hz rows' 148.07 MHz.

Not built, with the reason: Kawari's own outputs (WITH_DVI, NEED_RGB, GEN_RGB, GEN_LUMA_CHROMA, HAVE_FLASH): the host draws the picture
(D15); the display flags as rows of the menu's Kawari page: they stay hidden keys the utility sets (D14 asks for the same settings in
both; a page of flag rows is Alex's call).

**The 1581 (D24).** Drive A is Gideon's multi-mode drive in the form TRX64U-MultiCore's c64scpu builds it (`designs/c64_kawari/mm_drive/`:
copies of MultiCore's `cores/c64u` Gideon files, the 1571 removed there). Read from the code of commit "drive A is mm_drive":

| feature | before | now | file |
|---|---|---|---|
| drive A's type | 1541 only (`c1541_drive`) | `mm_drive`: 1541 or 1581, the type follows the mounted image (the drive library's `drivetype`, +0xD) | `drive_unit.vhd`, `mm_drive/` |
| memory path | `drive_mem.vhd`: LUTRAM line cache, its own DDR2 port (mig_arb client 2) | the same, as c64scpu's `c64u_drive_mem`: tags CPU 01, floppy 02, WD177x DMA 03, sound 04; the 64 K image at 0x0EE0000; the WD177x buffer is the library's `drv_buffer` in the app heap (DDR2) | `drive_mem.vhd` |
| WD177x, .d81 | none | at 0x10021800 (`drive_wd`, map `wd177x`), interrupt on ITU high 1 (Gideon's map; the library polls); `side` (+0x6) | `ultimate_sys.vhd`, `gateware/c64_kawari.toml` |
| capability word | 0x25E40202 | 0x25E40A02 (b11 CAPAB_MM_DRIVE) | `top.v` |
| 1581 ROM | none | `[[rom]]` "1581 drive" (`1581.rom`, `1581.bin`, `dos1581.rom`, 32 KB, `drive.put_rom1581`; never in the bitstream or the repository), the row "ROM for 1581 mode", "Set as 1581 ROM" on a 32 KB `.rom`; both ROM rows put through their own type's put op (before: `drive.set_rom`, the type the drive had at that moment) | `desc.toml`, `menu.toml`, `trx64u_ops.cc` |
| .d81 in the menu | none | Mount disk, Mount read only, Run disk, Browse; inside the image Mount & run, Real run; drive A's media `.d64,.g64,.d81`; "Create blank D81" | `menu.toml`, `ops_trx64u.txt` (`drive.set_1581_rom`, K14 step 2) |

Cost: ~+430 LUT, an upper bound: c64scpu's drive 2,140 LUT (synthesis, MultiCore `cores/c64scpu/trial/reports/build_trial_S2/
utilization_hier_synth.rpt`) against ours 1,712 (routed); floppy sound stays off (`g_audio` false), which c64scpu's figure includes.
Block RAM unchanged: 1 RAMB18 (`floppy_param_mem`), the WD177x FIFO in LUTRAM. With K1.8's ~+130: about 28,780 LUT of 32,600 (88 %,
from 28,221 = 86.6 %), 73 of 75 block RAM tiles as before; the ~3,800 LUT left are a routing margin at this density, not room.
Not built, with the reason: drive B and the 1571 (out in MultiCore's c64scpu too); a "Drive Type" row (the type follows the image, as
in the drive library); floppy sound (off before as well: `top.v` leaves the audio open, no CAPAB_DRIVE_SOUND). The SDK's `emu_ops.py`
caps (25E40202) and the user manual (release 0.3.1: "1541 only") follow with the next release.

## 5. Status and history

- 2026-11-29: repository created (D1), private, then public (D3); 7ccd48d the import (D2), 88c63f3 the handover documents; Actions disabled.
  Spec written; TODO.md restarted with K numbers (TRX64-Ultimate's list stays in that repository and in 7ccd48d).
- 2026-11-29: MultiCore put the builder row `kawari` on `TREX/trx64mc-builder` main 223c1b6 (Alex asked for it; `SOURCES` not yet switched).
  K1.1: `designs/c64_basic` -> `designs/c64_kawari`, `software/trx64u` -> `software/trx64uk`, the TOML A `c64_kawari.toml`,
  `tools/release_trx64uk.sh`, every reference outside `docs/` (paths, `trx64uk.cor`, the lane `core:trx64uk`, the artifacts, the bit file
  `c64_kawari.bit`). K1.2 in part: `ci/keys.sh` prints `c64uk-<key>` (`ci/order.py`, `ci/fetch_bits.py`, `ci/lane.sh`, `ci/lint.sh` follow),
  `ci/pkg.env` names this repository and the prefix `uk-`. Not renamed: the library names `trx64u`, `lib_trx64u.cc`, `trx64u_ops`. Checks run locally: `ci/lint.sh tree`, `bits:c64_kawari`,
  `core:trx64uk`, `ci/test_builds.py`: all pass. The benches `cart_equiv` and `lat` read commits of TRX64-Ultimate's history (`git show`),
  which this repository does not have (D2); they were already out of the CI (`ci/sims.txt`).
- 2026-11-29: D6 the identity (bcbdc61). The setup outside the tree (Q8), with Alex: the `trx64-builder` App installed on this
  repository; the builder's `SRC_API_TOKEN` extended to it; environments `vivado` (reviewer Jondalar, no admin bypass), `bitstreams` (custom
  rule `trx64-builder`, no admin bypass), `builds` (`main` and tags `v*`; `BUILDS_TOKEN` = Alex's new token `trx64uk-prerelease`, contents
  of `trx64mc-builds`) and the rulesets `no-rewrite`, `protected`, `tags`, all copied from TRX64-Ultimate; Actions on with its allowed-actions
  list and read-only workflow token. Left for MultiCore: `SOURCES` gains `kawari`.
- 2026-11-29: K1.2, D5's removals: `.gitea/workflows/`, `.github/workflows/ephemeral-a.yml`, `ephemeral-b.yml`, `ci/ephemeral/`,
  `tools/check_vivado_env.py` (it held `ci/vivado.env` equal to the Gitea bitstream stage); `tools/check_workflows.py` lists no exception;
  `ci/lint.sh` reads `.github` only. `ci/lint.sh tree` passes. The gateware key moved (comments in `ci/vivado.env`, `tools/vivado_lib.tcl`).
  Asked whether to bring the Hetzner runners back while the builder is busy, Alex: "Komm wir warten einfach bis der Runner frei ist, macht
  doch nix" (they stay out).
- 2026-11-29: first pipeline run 46288664971 (8373b27): lints green; the builder built `c64_kawari` (Vivado done 19:29 UTC after
  waiting for heavy slot 0) and then refused it: "the build ended green without the entry": `ci/bitstream.sh` named its cache entry
  `c64u-<key>` (`$board-$key`), the row expects `c64uk-<key>`. Fixed: the board `c64u` builds the entry `c64uk-<key>`. The key
  (`c64uk-1b38e084096dda68`) does not read `ci/bitstream.sh`; MultiCore asked to rename the green result in the builder's cache.
- 2026-11-29: MultiCore would not touch the builder's `/cache` (Alex's rule); Alex renamed the entry himself. Run 46301761085 (7e6df7e):
  the bitstream a cache hit, released as `uk-bit-c64uk-1b38e084096dda68`; the core lane red in `pack_cor.sh`: SDK 0.6.1's T273 D4 menu rule
  (`menu.pad_map_port`). Taken over from TRX64-Ultimate `u24-c64re` (TRX64U-FW's fixes, paths renamed): 2809c14 (the task's label
  "Map buttons, port 2"), 0bc824b (SDK `sdk-0.6.2-64bc8486`: `GET /v1/info` is JSON again), cda910a (the monitor's heap peak 50244),
  8438e6f (`ops_trx64u.txt`: the base's `picture.apply` 0-10 and `analog.apply` 0-3).
- 2026-11-29: run 46302862292 (bd607aa) green end to end; `trx64uk.cor` pre-released as `uk-main-bd607aac`. Baseline of the bitstream
  (`c64uk-1b38e084096dda68`, still trx64u's gateware): 28,538 LUT (87.5 %), 64 of 75 block RAM tiles, 34 DSP, WNS +0.232 ns; `trx_engine`
  1,435 LUT / 4 RAMB36, `trx_dbg` 765 LUT / 2 RAMB36 / 2 DSP, `drv_dbg` 48 LUT.
- 2026-11-29: K1.3, the application's part of D7/D8: the libraries `ring` and `monitor` and the folders `ring/`, `monitor/`, `trxmon/`,
  `fwabi/`, `tests/monsrv/` removed; `c64_go` removed (the start is typed; a program below $0400 is refused); the menu's Timewarp and Monitor
  pages, their keys and tasks, the Recording group (Save frame, Save the ring), Save .C64RE dump, Load state / Load ring (.c64re, .c64rering,
  .trxring), the settings Timewarp Ring and Instruction Trace; their operations and states in `ops_trx64u.txt`; the core hooks `menu_closed`
  and `menu_video` null; the capability `ring`; `pack_cor.sh` (no twfont, no ring/monitor sources), `ci/lint.sh` (lint-src on base and uci, no
  monitor gate), `tools/emu_ops.py` (no ping on TCP 4312). Local: `ci/lint.sh tree` and `core:trx64uk` pass; pack and emulator in the CI.
  Left for Q7: the board tests under `tests/` that use TCP 4312 or the JTAG debug path, `tools/c64re_read.py`.
- 2026-11-29: K1.3, the gateware's part of D7/D8, and D12. Removed: `trx_engine.v` (and the write-log taps in `c64_mem`, `cart_slot`,
  `c64_top`), `trx_dbg.v`, `drv_dbg.v`, `rv_dbg.v` (and `rv_tap`), `con_ring.v`, `jtag_dbg.v` with `bk_mem` and the JTAG window, the state
  bus's staging, restore and SB_LOAD (the cores keep their ports, inputs tied inactive), snapshot and capture (CAP_CTRL, the `cap_tgl` IRQ),
  STOP_POS/RESUME_PHASE, the look unit (LK_REQ/LK_RES and `lk_*` through `c64_top`, the arbiter, REU, cartridge, SID, sampler, turbo,
  `dma_win`), the `jtag_tck` constraints; `build.tcl` refuses a non-empty TRX_FEATURES. Kept: `dma_win`'s DMA, TX_VIEW (its reader
  `c64_text`), the machine pause and freeze (GATE_CTRL frz/halted/shut), the turbo's `sb_vic`/`sb_cia` reads; the drive halts with the
  machine pause (`drv_halt_s[1]`). No kept feature used the engine's COPY/FILL. CAPS 0xFF -> 0xF1, CAPS2 0xF7 -> 0x42, CAPS3 b1 (the look
  covers the I/O page) cleared, IRQ b1-b3 read 0; the TOML A follows. D12: `designs/ddr2_test/`, `designs/hdmi_test/`, `tools/ddr2_status.py`
  removed; the DDR2 benches of the kept controller moved to `designs/c64_kawari/sim/ddr2/` (the `ddr2_test` bench went with its design);
  `tools/load.sh` and `tools/vivado.sh` default to `c64_kawari`; `PROVENANCE.md`. Benches dropped: ring, dbg, dbgsess, statebus, rvdbg, apply,
  cart_equiv (needs TRX64-Ultimate's history), ddr2_test; checks dropped from kept benches: cart_unit's look checks, cart's peek and
  action_replay_on, pause check 4 and the state bus following DMA, turbo's restore through staging, slot's lens and lens_soak (lens_pause is
  pause_soak over DMA), uci_core's look block, ultsys's debugger-stop control. Local: yosys elaborates `top` and `c64_core` (hierarchy
  -check), nvc analyses the build's VHDL; PASS: mig_arb, reu_map, trx_io, cart_unit, still60, the six DDR2 benches (iverilog), reu, steal,
  uci_core, input_core, cart, slot, turbo, dma_io (its bench rot fixed), sampler (Verilator); pixlayer fails as it does at HEAD (frame 4
  underrun, 49 lines); the GHDL benches (ultsys, pause, drive, drive_mem, uci, dma_bus, eth, usb, dcache, flash_*, rvmul) only in the CI;
  `ci/lint.sh bits:c64_kawari`, `core:trx64uk`, `tree` pass. The room it made comes from the next build. Left: `drive_unit`'s debug outputs
  and Gideon patches 0004/0005 stay, unconnected; the text layer stays (TX_VIEW, `c64_text`) although D10 lists it; Q7 (`tools/trxdbg.py`,
  the JTAG board tests, the app's JTAG load into an SRAM bitstream).
- 2026-11-29: the cut measured by a synthesis-only run on the builder (same image, heavy lock; `synth_design` stops before `opt_design`):
  bd607aa's tree 29,656 LUT / 64 tiles / 34 DSP after synthesis (routed: 28,538 / 64 / 34), 2efe093 25,004 LUT (76.7 %) / 58 / 32.
  Routed (run 46314753227, `c64uk-61486e4b16d2a740`): 24,246 LUT (74.4 %), 58 of 75 tiles, 32 DSP, WNS +0.082 ns.
  414f0a9 (Kawari v1.20, all extensions) after synthesis: 28,001 LUT (85.9 %), 75 of 75 tiles (63 RAMB36 + 24 RAMB18), 35 DSP;
  Kawari 4,708 LUT and 17 RAMB36 (its video RAM 16).
- 2026-11-29: the first Kawari build: run 46316725561 (414f0a9) green end to end, bitstream `c64uk-65265df8364e202c`: 27,155 LUT
  (83.3 %), 75 of 75 block RAM tiles, 35 DSP, WNS +0.075 ns; Kawari 4,620 LUT routed. `trx64uk.cor` pre-released as `uk-main-414f0a93`.
  Not yet on the board. Room for block RAM without DDR2 (read 2026-11-29, Alex asked what could move to DDR2): the ROM block holds 32 KB
  for 20 KB (2 tiles), Kawari's COLOR_REGS sits on a RAMB36 (1 tile), the overlay's screen and colour RAM could fetch lines from DDR2
  like `pix_layer` (~1.5 tiles); C64 RAM, ROMs (the turbo reads both every clk2x edge) and Kawari's video RAM cannot.
- 2026-11-30: all benches of `ci/sims.txt` (tier 2, `ci/sims.sh -t 2 -f`) on 414f0a9 in the CI's sim image on the builder: 40 PASS
  (turbo, slot, steal, reu, uci_core, ultsys, input, cart_unit, scaler, still60, the DDR2 benches, ...), pixlayer FAIL (frame 4 lines
  64/82/100 underrun, the A/V port line), as before the cut. The pipeline's Sims job is skipped on a push to main.
- 2026-11-29: K1.4, U25 A and B in one step (D11): `cores/icepi/vicii-kawari/hdl` is Kawari v1.20 (64bd988) with m1nl's icepi-zero
  commits dbdc3d9..0ca04f4 and our patches 0019-0023 (`vicii-kawari/patches-v1.20/`, every conflict and its resolution in
  `vicii-kawari/PORT.md`); our class of edits: `snap_ok` and `sprite_quiet` dropped (D8), `pix_*`, `fw_*` (turbo) and `sb_regs` (the turbo's
  VIC reads, not only the state bus) carried. Config `cores/icepi/vicii_kawari.vh`: WITH_EXTENSIONS, WITH_RAM, WITH_64K,
  CONFIGURABLE_RGB, CONFIGURABLE_LUMAS, HIRES_MODES, HIRES_RESET, WITH_MATH, WITH_BLITTER, WITH_CPU_COPROC; not WITH_DVI (Kawari's own
  HDMI was unused: `c64_core.v` leaves its outputs open), NEED_RGB, GEN_LUMA_CHROMA, HAVE_EEPROM, HAVE_FLASH; `D4X_MUX_ROW_P 1` (5152fbb
  whole). Wrapper: `snap_ok` out, `cpu_reset` in (HIRES_RESET; a C64 reset does not reset the VIC here). Sources: `registers.v` +
  `registers_common.vi`, `addressgen.v`, `videoram_cpu.v`, `cpu6502.v` (Arlet Ottens' 6502, his notice in LICENSING.md) in build.tcl and
  the 14 bench scripts; `registers_scaled.v`, `hires_dvi_sync_scaled.v`, `addressgen_spartan.v`, `luma_rev3.bin` gone. Local: yosys
  elaborates `c64_core` with it (no port errors, no implicit nets in Kawari); the port agent's iverilog/yosys/verilator checks and a
  two-frame PAL smoke run in `PORT.md`. Open: Q4 (hires picture), Q9 (turbo vs. extension registers), Q3 (persistence).
- 2026-11-30: tried for D15's block RAM: `c64_mem.v`'s ROM block (32 KB for 20 KB of ROMs) declared 24 KB. Synthesis (af7cb7d, not
  kept): still 4 RAMB36 per lane, 75 tiles: Vivado slices 12K x 8 by width into 16K x 2 primitives. Saving the 2 tiles needs a split by
  depth (3 x 4K x 9) with a mux behind the block RAM, on the turbo's half-cycle read path (`tb_rom_*`, T29 §12.9): not done.
  The benches that read the ROMs passed on it (turbo, slot, steal, reu, uci_core, input, ultsys).
- 2026-11-30: K1.5, Kawari's part (§4 K1.5): our patches 0024-0026 (trx64uk 06-08, `vicii-kawari/PORT.md`): `pix_h`, `pal_w` and
  COLOR_REGS in distributed RAM, HOST_LUMA_CHROMA and `luma_o`; out through `vicii_kawari.v`, `c64_top.v` and `c64_core.v`. Local:
  `patch -p1` of the three on the tree before gives `hdl/` byte for byte; yosys elaborates `c64_core` (build.tcl's sources) and `top`
  with no implicit nets in the touched files.
- 2026-11-30: K1.5, the host's part (§4 K1.5): `kw_pal.v` (the copy of COLOR_REGS, written by `pal_w`); `vic_scaler.v` with a ring of 56
  lines x 800 half pixels (six banks, one more read stage: 4 ce), `kw_pal`, `ph`/`pal_w` ports in place of the C64_PALETTE port;
  `av_out.v` RGB from `kw_pal`, Y/C from `luma_o`; `top.v` wires them; `tools/hdmi_modes.py` RING 56 (`hdmi_modes.vh` regenerated, the
  margins' comments). Benches: `tb_scaler.v` with Kawari's dot timing, the 56 x 800 ring addresses, Kawari's reset palette against
  `colors.bin`, `+extra` writes `pal_w`, `+hires` (five runs) shows 800 half pixels; `tb_av_out.v` checks hires at full resolution on
  RGB and Y/C, a COLOR_REGS write, Kawari's luma, amplitude and phase; `tb_overlay.v` on the new ports. Comments that named the app's
  palette as the picture's: `c64_text.v`, `ultimate_sys.vhd`, `u64cfg.cc`, the TOML A's `c64_palette`.
- 2026-11-30: K1.5 measured (synthesis only). Without the LUT ROM below: 75.5 block RAM tiles of 75 (63 RAMB36 + 25 RAMB18), does not
  fit. `av_out.v`'s sine ROM (three reads: sin, cos, Kawari's phase; 2 RAMB18) goes to LUT ROM (`rom_style "distributed"`, the same
  table and registered reads). d868989 (on 9ac7a46, `c64_mem.v` as there): 74.5 tiles of 75 (63 RAMB36 + 23 RAMB18; one RAMB18 left),
  28,393 LUT (+392 against 414f0a93's 28,001; routed about 27,600 of 32,600), 38 DSP (+3). Not routed, timing not measured.
  `ci/sims.txt`: avout's timeout 600 -> 900 s (the bench took 524 s here).
  Benches (local, iverilog): scaler PASS (21 runs, 5 hires, 3 controls caught; 4,853 s CPU, so about 1,620 s at CI's JOBS=3 of 2,400),
  avout PASS, overlay_sim PASS, hdmi_timing, mode_req, udp_audio, text_geom, still60 PASS; pixlayer fails as on main (frame 4 lines 64,
  82, 100 underrun; the A/V port's layer lines), its inputs untouched. Not run: the board.
- 2026-11-30: D20, the UDP streams out of the gateware. Removed: `udp_stream.v` (the VIC stream), `udp_audio.v` (the audio stream),
  `stream_mux.v` (it only took turns between those two), 375 lines; their instances in `top.v` and its arbiter (`own_mac`/`own_st`), which
  gave the RMII transmitter to the MAC or the streams frame by frame: the MAC's byte stream now goes straight into Gideon's
  `rmii_transceiver`, as his `ethernet_rmii.vhd` wires it (the RISC-V's Ethernet, lwIP with FTP, REST and the rest, keeps its path; the
  receive side was never shared). `ultimate_sys.vhd`: the ports `stream_ena`, `udp_we`, `udp_addr`, `udp_wdata`, the region `r_udp`
  (0x10190000-0x101900FF, the header templates: now no region, acked, reads 0) and U64_ETHSTREAM_ENA's register (0x1010040F: page RAM now,
  reads back what was written). The debug stream (id 2) never had gateware. No clock-domain crossing is left: the senders' toggles and
  synchronizers were inside the three modules; `snd_l`/`snd_r`, `audio_sample_en` and the pixel stream keep their other consumers (I2S,
  HDMI, scaler, A/V, pixel layer). CAPS 0xF1, CAPS2 0x42, CAPS3 and the ITU capabilities 0x5E40202 stay: none of their bits names a stream
  (CAPAB_ETH_RMII is the MAC). The TOML A had no stream block; its comments' line citations of `ultimate_sys.vhd` and `top.v` follow the
  shift, and those that were stale before (page 2's and page 3's registers, the ICAP read, `mix_spk`, every `top.v` one) point at the
  right lines now, as do `u64cfg.cc`'s and `cart_base.c`'s. Benches: `udp_audio` dropped (tier 1: `tb_udp_audio.v`, `check_audio.py`) and
  the `udp_stream` half of `sim/ntsc` (not in the CI); `eth` without the stream sender and the arbiter (the MAC straight to the transceiver,
  as `top.v` has it); `dma_bus`, `input`, `usb` without the stream ports. `build.tcl`, `PROVENANCE.md`, `ci/sims.txt`, `ci/sims.deps`,
  `tools/check_public_tree.py` (the bench's exception), `BUILD.md` follow. Left: the base still registers the stream operations (Q10); the
  board tools that read the video stream (Q11).
  Local: yosys elaborates `top` (build.tcl's 42 glue files) with the same 65 warnings as before and no implicit net; nvc analyses
  build.tcl's VHDL and the dma_bus, input, usb and eth benches (control: the old `tb_dma_bus.vhd` is refused, "no port named STREAM_ENA");
  eth PASS under nvc (40 of 40 frames; control: Gideon's unpatched `eth_transmit.vhd` FAILs, 19 frames cut); ntsc's mode_ctl PASS;
  `ci/lint.sh bits:c64_kawari`, `core:trx64uk` (rtl_check: 36 blocks, 145 properties), `tree` pass.
- 2026-11-30: D20, the application's part. `base/menu.toml`: the System tab's page Streams (group `Streams`, anchor `F8/expert/Streams`)
  with its four rows (Start and Stop VIC stream, Start and Stop audio stream: `stream.start`, `stream.stop`, the states `stream.vic`,
  `stream.audio`, `stream.vic_on`/`_off`, `stream.audio_on`/`_off`) and the two settings only the streams read (`Stream VIC to`, `Stream
  Audio to`); the Network heading opens Network settings and FTP hosts. Nothing of ours served the streams (no `stream.*` in `base/*.cc`,
  no stream capability in `desc.toml`, none in the software README): the operations and states are the base's (Q10), so `ops_trx64u.txt`
  keeps its three operations and nine states. `pack_cor.sh` run locally (u64-build-env through `container`; the packed bitstream
  c64uk-1b38e084096dda68's, the ops do not depend on it): record 6 against the list, the symbol check and the heap check pass; ue2emu's
  export equals `ops_trx64u.txt` (375 lines, none missing, none extra), `stream.*` among them. (A shared `c64.cfg` with trx64u was assumed
  here; wrong: trx64uk keeps `/SD/cores/trx64uk/trx64uk.cfg`, see D6's correction.)
- 2026-11-30: D20 measured (synthesis only, 9063219, the gateware of 78e6b65): 27,782 LUT (85.2 %; -611 against d868989's 28,393), 25,967
  FF (-1,247), 73 block RAM tiles of 75 (63 RAMB36 + 20 RAMB18; -1.5 tiles, 2 left), 38 DSP (same). d868989's hierarchy had `vstream` 301
  LUT / 625 FF / 2 RAMB18, `astream` 250 / 592 / 1 RAMB18, `smux` 10 / 3; `ult` now 55 LUT less. Not routed, timing not measured.
  Benches in the CI's sim image on the builder (`ci/sims.sh -t 2 -f`): eth, dma_bus, input, ultsys PASS. `sim/usb/run.sh` (not in
  `ci/sims.txt`): ultimate_sys elaborates with the real RISC-V, tb_usb_phy PASS, tb_usb FAILs at its first ITU read ("00000D reads C4,
  expected 80") on b88f9f8 too: older than D20, left as it was.
- 2026-11-30: K1.5 built: run 46420162295 (f4d8f1b) green end to end, bitstream `c64uk-badd07274dae7cfd`: 27,536 LUT (84.5 %), 74.5 of
  75 block RAM tiles, 38 DSP, WNS +0.094 ns; `trx64uk.cor` pre-released as `uk-main-f4d8f1b1`. Not yet on the board.
- 2026-11-30: D20 routed: run 46427263626 (c46c49d) green end to end, bitstream `c64uk-f7eee67242409a4d`: 26,921 LUT (82.6 %), 73 of
  75 block RAM tiles, 38 DSP, WNS +0.207 ns; `trx64uk.cor` pre-released as `uk-main-c46c49d5`.
- 2026-11-30: K1.6, the gateware (§4 K1.6): Kawari with HAVE_EEPROM, patch 0027 (trx64uk 09: m1nl 05 had left HAVE_EEPROM's `rst`
  up for good; the host's write port; the port pointer moves only for CPU writes), `cores/icepi/kw_eeprom.v` (the EEPROM's commands from
  a 1 KiB LUT RAM image, the app's window, the live push), `tools/kw_image.py` and `designs/c64_kawari/mem/kw_image.mem` (the bitstream's
  image), `trx_io.v` page 9 and `IRQ_CAUSE` b1, `c64_core.v` (RELOAD through the System Mode switch's restart, `kw_hold`), `top.v`,
  `c64_top.v`, `vicii_kawari.v`/`.vh`, the TOML A block `kawari_eeprom`. The bench `kw_eeprom` (iverilog, ~30 s): the bitstream's image
  in Kawari's chip, black level, palette and lumas; an image the app wrote changes nothing until RELOAD, then the 6567R8, colour 6 (in
  Kawari and `kw_pal`), black level and colour 5's composite values; the utility's persist write (unlock, flags 0x60, port 1) lands in
  bank 0 only, DIRTY, WCOUNT 1, `IRQ_CAUSE` b1; the live push of 0x48-0xA2 changes colours, luma and burst in Kawari and `kw_pal` with
  no register write on the bus (the counter counts the unlock's four) and the port pointer unmoved; the window answers while the gated
  clock stands, the push waits and completes after. Local: `trx_io`, `cart_unit` PASS; yosys elaborates `c64_core` (51 implicit-net
  warnings of the reDIP SID's generate blocks, as before; one more "deep recursion" note) and `top` (no implicit net); `ci/lint.sh
  bits:c64_kawari`, `core:trx64uk` (rtl_check: 37 blocks, 145 properties), `tree` pass; `patch -p1` of 0027 reproduces `hdl/`.
- 2026-11-30: K1.6, the app (§4 K1.6), on Alex's rule for this step ("NICHT iterieren. Alles coden, alles bauen, dann schauen wo es
  failed"): everything written first, the pipeline finds what fails. `base/kwcfg.cc`/`.h` (the keys, the start, the poll, the live
  path, the page's rows, D17's chip rule, D21's palette, the command interface's palette), `base/kw_factory.h` (`tools/kw_image.py`
  writes it with the `.mem`; `ci/lint.sh core:trx64uk` checks both), `menu.toml` (the page Kawari on F5 Video, the 24 bank texts, the
  flags; `Palette Definition` out; the `.vpl` actions), `u64cfg.cc` (the palette is Kawari's: `u64cfg_show_palette`; `fx_video` calls
  `kw_follow_mode`; the power-on mode for the chip), `c64core.cc` (the init hook and `c64.service` call kwcfg), `lib_trx64u.cc` and
  `ops_trx64u.txt` (seven operations and two states new, `u64.palette` and `u64.palettes` gone: 186 operations, 196 states),
  `app/toml_b.toml`. The design's 395 keys changed to 24 texts and a page of the running chip (the base's 340 settings and 16 KB `.cfg`).
  Local: record 6 compiles with the operations check (237 core settings, 5,958 values, 66,007 bytes); the app compiles and links in
  `u64-build-env` (`kwcfg.cc` without a warning of its own) and the symbol check passes; `pack_cor.sh --no-build` then stopped at
  copying the TREX CRT sub-app (not built here), so no `.cor`, no emulator run; `ci/lint.sh tree`, `bits:c64_kawari`, `core:trx64uk`
  pass.
- 2026-11-30: SDK 0.6.3 pinned (`sdk-0.6.3-c76404e7`, MultiCore's #191): the crash guard's counter is cleared on the RUN/STOP way back
  from the ROM dialog, and a start message says when the guard skipped the libraries (the lock-out found on the board, reported to
  MultiCore with Alex's go). API headers and ABI unchanged; `build.sh --check` passes.
- 2026-11-30: K1.6 built: run 46467592551 (e719ae8) green end to end (lints, Vivado, the .cor pack with its ops check, the emulator test),
  bitstream `c64uk-3f0f53ad0077c6ea`: 28,221 LUT (86.6 %; +1,300 against c46c49d), 73 of 75 block RAM tiles, 38 DSP, WNS +0.079 ns;
  `trx64uk.cor` pre-released as `uk-main-e719ae81`. Not yet on the board.
- 2026-11-30: first board result (Alex, `uk-main-38fe5f1d`): "Elite Kawari läuft... die 25fps version": the Kawari port of Elite, its
  25 fps version, runs on trx64uk.
- 2026-11-30: release v0.1.0 (Alex: "ein einfach release ... nur .cor file"): GitHub release of this repository with `trx64uk.cor`
  only, the bytes of the pre-release `uk-main-38fe5f1d` (the build on the board; the tag at 19bffc8 adds only docs). The tag build's
  run 46514050423 was cancelled during its tier-2 benches (Alex: "das wird ewig dauern"), so no bench ran for this release and
  `tools/release_trx64uk.sh` was not used (it publishes every file of a tag build's pre-release).
- 2026-12-01: D22 decided (the Hetzner switch, port of TRX64-Ultimate U27).
- 2026-12-01: D23 decided (100 % of Kawari's scope, the 6567R56A's host timing included).
- 2026-12-01: D22 built as K2 (workflows, `ci/ephemeral/`, checks, docs), merged to main; its proof runs and history: K2 §8.
- 2026-12-01: K1.8 written (§4 K1.8), on Alex's rule (all code first, one pipeline run): the 6567R56A's raster through HDMI (rows 12-15,
  ~61 Hz, exact CDCE locks), the scaler and the A/V port; 576p / 480p show every hires half pixel (cropped window); Kawari patch 0028
  (trx64uk 10): CAP_LO in the utility's bit order with RGB, DVI, composite and config-luma set, the display flags as registers that the
  host follows (HDMI raster lines, A/V white line, NTSC-50, LumaCode); the app restarts Kawari on a changed flags key and logs no
  R56A warning any more. K1.6's two open lines were wrong or are closed (Kawari persists no co-processor, cursor or extended palette
  register). Benches adjusted and extended: `tb_av_out` (+r56, +wl, +n50; 7 runs), `tb_scaler` (rows 12-15, three crop hires runs;
  33 + 8 runs), `tb_mode_req` (family 2), `tb_text_geom` (rows 12, 14), the pixel layer's two; compiled with iverilog, not run.
  Local: `tools/hdmi_modes.py check` and `selftest` (17 of 17) pass; `patch -p1` of 0028 reproduces `hdl/`; yosys elaborates Kawari
  (`vicii_kawari`, `hierarchy -check`) and reads `top` with its glue, no implicit net; `ci/lint.sh bits:c64_kawari`, `core:trx64uk`,
  `tree` pass. Not yet built by the CI, not on the board.
- 2026-12-01 (D24): the 1581 in the same step (§4 K1.8): drive A is Gideon's `mm_drive` as c64scpu builds it (1541 or 1581, no 1571),
  the same `drive_mem` / DDR2 path, no new block RAM (~+430 LUT, from c64scpu's synthesis report); the WD177x at 0x10021800 on ITU high
  interrupt 1, CAPAB_MM_DRIVE (0x25E40A02, which replaces the 0x5E40202 of the D20 entry above). trx64uk mounts `.d81` images, has a
  1581 ROM row, its `[[rom]]` and "Set as 1581 ROM"; the ROM rows put through their type's put op. Benches `sim/drive`, `sim/pause` and
  the `ultsys` stub follow (not run). Local: nvc analysis and elaboration of `ultimate_sys` and the drive benches' file lists, yosys
  reads `top.v` without implicit nets, the lints pass. Not yet built by the CI, not on the board.
- 2026-12-01: K1.8 + 1581 built on Hetzner (K2; VIVADO_HOST=hetzner by Alex's switch run 46736825228): run 46734924729 attempt 2
  (3715e98) green end to end, bitstream `c64uk-ab2dfc0507cbd0a9`: 28,716 LUT (88.1 %; +495 against K1.6), 73 of 75 block RAM tiles,
  38 DSP, WNS +0.216 ns; `trx64uk.cor` pre-released as `uk-main-3715e989`. Not yet on the board.
- 2026-12-01: D25: the schedules of the nightly and the Hetzner sweep removed (both workflows disabled at once, then by hand only).
- 2026-12-01: the sweep's schedule back (hourly at minute 17, re-enabled): D25 is the nightly only (Alex: "soll ich arm werden ?").
- 2026-12-02: board (Alex, `uk-main-6cfebfc8`): after the chip 6569R3 -> 6569R1 (picture fine) and F8 "Restart core" the HDMI picture
  was shifted down, the window's bottom lines on top; the page then showed 6569R3 again. Cause read in the code: the scaler locks the HDMI
  frame once, Kawari's RELOAD restarts its raster at a random point, the 56-line ring is then read at the wrong rows. D26 decided and
  written: the lock check (`vic_scaler.v`), `tb_scaler` +jump (six VIC restarts, control +mut=4), the cold start hook. Local
  (iverilog): the six restarts (rows 0, 2, 7, 9, 13, 15) aligned again and checked, the control caught ("no align within 2 VIC
  frames"), rows 0 and 8 (+change +palette +scan) without a false relock; lints pass; the app not compiled locally (no RISC-V
  compiler here). Why the page showed 6569R3 after the restart is not found in the code (no path sets the chip back); to be watched
  on the board.
- 2026-12-02: D26 built: run 46834842721 (20cb75e) green end to end on Hetzner, bitstream `c64uk-e4db7628036caf4f`: 28,751 LUT
  (88.2 %; +35 against K1.8), 73 of 75 block RAM tiles, 38 DSP, WNS +0.117 ns; the app with the cold start hook compiled and packed,
  the emulator test passed; `trx64uk.cor` pre-released as `uk-main-20cb75e7`. The benches did not run in CI (a push to main runs
  them on demand only, `[sims]`); the whole scaler bench ran locally instead: PASS (11 rows x 3 scales, 5 scale changes, palette
  writes and scan lines, 8 hires runs, 6 VIC restarts, 4 controls caught). Not yet on the board.
- 2026-12-02: board (Alex, `uk-main-20cb75e7`): Kawari demo 1's `ball.prg` turns the ball red. Read with c64re: a 320x200x16 bitmap
  in Kawari's video RAM, colours 1-8 red and 9-15 white, rotated by one each frame at raster $FF through the register overlay (port 1
  writes, port 2 reads, `INC $D03C` moves port 2). Simulated (c64_core under Verilator, a scratch harness, 1.5 M cycles): every read of
  $D03C returned $FF, 98 of 500 port reads wrong, every colour $3E1616 from the second frame. Cause: `c64_turbo.v` answered every
  read of $D030, $D031, $D03C (6-bit decode: every mirror) and $D07A/$D07B at normal speed, its switch off too ($FF), ahead of the VIC
  (`c64_bus_arbiter.v` `tr_oe`). D18 (decided 2026-11-30) had never been built: no step, no TODO line, Q9 still listed open.
- 2026-12-02: D18 built. Kawari patch 29 (`kw_ext_o` = `extra_regs_activated`) through `vicii_kawari.v` and `c64_top.v` to
  `c64_turbo.v`: the turbo registers answer a read only while Kawari is locked and their own switch is on, and take a write only while
  it is locked; in turbo Kawari's $2F-$3F (every mirror in $D000-$D3FF) are bus cycles while it is unlocked, and a write to $3F is one
  while it is locked (the unlock in turbo). Bench: `sim/turbo/run.py kawari` (new, `t/kawari.asm`; 1 MHz with the switches off and
  on, turbo N=16 through $D031 and manual: unlocked port 2, `INC $D03C`, math, video RAM, overlay and a mirror answer from Kawari and
  the turbo keeps its state; locked again the turbo registers answer as switched) and `regs` PASS; control (the module before D18)
  FAILED 7 of 16, in all four cases. `ball.prg` on the fixed tree (the scratch harness): 4500 port reads, 0 wrong, the rotation one
  colour a frame. `ci/lint.sh bits:c64_kawari` ok; yosys parse of c64_core: no new implicit nets; `patch -p1` of 0029 reproduces
  `hdl/vicii.v`. Not yet built in CI, not on the board.
- 2026-12-02: D18 in CI, run 46944339525 (695cd23, `[sims]`): Vivado on Hetzner built and published `c64uk-228629fb3644b36d` (hz_vivado
  14 min 37 s). Its tier-2 sims job (3 h 57 min) ended red, so the bits lane (`matrix.yml:456`) with pack and pre-release was skipped:
  no `.cor` from that run. 35 PASS (turbo 2726 s, slot, steal, reu, uci_core, ultsys, input, the DDR2 benches, ...), 6 red, not only
  `pixlayer` as said at first: `pixlayer` FAIL (TRX64-Ultimate fixed it after our import base 7f1ceeb: e50aee6, 2026-11-30, the A/V pair
  as two fetch jobs; HDMI loses up to 3 lines a frame, a gateware bug); `kw_eeprom` FAIL in 0 s (iverilog of the sim image refuses
  `lumacode_p1/p2` used at `vicii.v:1099` and declared at `:1218`); `hdmi_timing` FAIL (modes 12-15 exist, the bench wants them absent:
  K1.8's rows); `scaler` (3600 s), `avout` (1500 s), `text_geom` (1800 s) TIMEOUT on GitHub's runner, which TRX64-Ultimate gives 1.5 times
  its timeouts (K3 takes that). TRX64-Ultimate's run 46559760817 passes all five of its own. None of the six was in the TODO; now in
  K1's row. A documentation push starts no run (`pipeline.yml` paths-ignore), so the pipeline is
  dispatched on main (extra none): run 46976807646 (e9fb908) green, no Vivado, the core lane packed `trx64uk.cor` with the D18 bitstream
  (artifact `deliver-trx64uk`). A dispatched run makes no pre-release (`pipeline.yml` prerelease: push events only); `uk-main-<sha>` comes
  with the next push to main that is neither docs-only nor `[sims]` while benches are red.
- 2026-12-03: K3's run 46978737833 (9513d1e, `[sims]`, 4 h 32 min) at 150 % timeouts: 37 PASS, among them `scaler` (5010 s alone) and
  `text_geom` (1337 s alone); red: `pixlayer`, `kw_eeprom`, `hdmi_timing` as before, `avout` TIMEOUT after 2250 s. Alex: "Nimm die benches
  aus der Pflicht Pfad", for the known red ones: these four are in `ci/sims.red` (K3 §2), reported, not fatal; a fifth red bench still
  stops the lane. Their fixes stay open in K1's row.
- 2026-12-03: D18 pre-release: run 47050682127 (b0cab55, push without `[sims]`) green, no Vivado (`c64uk-228629fb3644b36d` restored),
  published `uk-main-b0cab555` in the builds repository (`trx64uk.cor`, `trex_crt.u2a`). Board test of D18 by Alex open.
- 2026-12-03: board (Alex, `uk-main-78a7a177`, a video): Kawari demo 1's `ball.prg` shows the ball red and white, turning (the
  video's frames read): D18 holds on the board. Alex: "Voila ! Gute Arbeit".
- 2026-12-03: K3's run 47100057505 (68614b0, `[sims]`) green: `avout` passed in 2031 s on the code of its two timeouts, so it was the
  runner's speed: out of `ci/sims.red`, timeout 2000 s (Alex, K3 §5). Red and in `ci/sims.red`: `pixlayer`, `kw_eeprom`,
  `hdmi_timing`. Pre-release `uk-main-68614b02` (the K4 bitstream `c64uk-44abd1519565f591`).
- 2026-12-03: release v0.2.0 (Alex: "Der stand ist gut, mach einen 0.2.0 Release bitte"). The first tag (575b72e) came before the
  README's status was updated; Alex chose to tag again: tag run 47154582583 cancelled, the tag deleted, README (9bf25e0), tag `v0.2.0`
  on 9bf25e0. Tag run 47155628904 green (39 benches from the cache, the three of `ci/sims.red` reported), pre-release
  `uk-v0.2.0-9bf25e0c`; `tools/release_trx64uk.sh` checked it and published its four files (Alex: all of them, not only the `.cor`).
  SHA-256 of `trx64uk.cor` 96cb495c3a86d4531d371abb9658506b082d35995ad646ab59444e0c84fd3c26. The script titles a release "TRX64
  Ultimate <x.y.z>" (`tools/release_trx64uk.sh:127`): renamed to "TRX64 Kawari 0.2.0" by hand; the script says "TRX64 Kawari" since
  (Alex: "Ja bitte").
- 2026-12-04: HDMI audio, the IEC 60958 channel status block. The MultiCore session reported its T283 (issue #189 there: a strict TV,
  Sony KDL-22S5700, played no sound): `packet_picker.sv` tested the frame counter's old value, so the counter reached 192, every block
  was 196 frames and carried two B flags 4 frames apart. Ours had it too: `hdmi_enc/packet_picker.sv:111-113` (in the bitstream,
  `build.tcl:125`) and `cores/icepi/hdmi/packet_picker.sv` (its instance in `vicii_kawari.v` is under `WITH_DVI`, not built). Alex:
  "machen, bauen". Both files are MultiCore's 5175223b8 byte for byte (Mikey351AU's patch: wrap on the new value), `packet_picker.diff`
  regenerated (only its hunk lines moved; equal to MultiCore's but the paths), PROVENANCE's HDMI row corrected (the fork, `WITH_DVI`).
  Check (local, not in CI: this tree has no encoder bench): MultiCore's `host/sim/hdmi_enc/tb_hdmi_enc.v` at 5175223b8, which checks
  that B flags are 192 frames apart, run on our `hdmi_enc/` in mode 0: PASS, 4 blocks checked; the old `packet_picker.sv` FAIL, 5 of 9
  blocks 4 frames long. Board: HDMI sound still plays (Alex).
- 2026-12-04: run 47311308695 (bb08ab5) green on Hetzner: bitstream `c64uk-749e092b4a1dac1e`, 28,752 LUT, WNS +0.018 ns, all timing
  constraints met; pre-release `uk-main-bb08ab51`. Alex: release 0.2.1 with it; README's status names v0.2.1 before the tag.
- 2026-12-04: release v0.2.1 (https://github.com/Jondalar/TRX64-Ultimate-Kawari/releases/tag/v0.2.1), tag on 137d86a. Tag run
  47316060990 green: the bitstream from the cache (`c64uk-749e092b4a1dac1e`), 10 of 42 benches run, the three of `ci/sims.red`
  reported, the cache saved; pre-release `uk-v0.2.1-137d86a0`, checked and published by `tools/release_trx64uk.sh` (four files).
  SHA-256 of `trx64uk.cor` 3fd5158d085fdc4401a49b5d4b37c58acc88c88bea0ecdab319b8e4cc8261864.
- 2026-12-05: board, v0.2.1 (uploaded by FTP, size checked): HDMI sound plays (Alex: "ton ist einwandfrei"). His screen is not a
  strict one: the test shows the fix keeps the sound; a strict sink with it was MultiCore's (#189's reporter, their NES). The test of
  2026-12-04 ~18:40 ran `uk-main-78a7a177` (v0.2.0's bitstream, without the fix).
- 2026-12-05: Alex: release 0.2.2 ("Mach 0.2.2 ja"; to MultiCore: "1, saubere Version 0.2.2", the build MultiCore 0.3.0 RC3 pins),
  the content of `uk-main-c14cec99`: K4's U29 D9 (port 1's POT comparators not crossed) and D10 (Mouse Sensitivity default 1).
  README's status names v0.2.2 before the tag.
- 2026-12-05: release v0.2.2 (https://github.com/Jondalar/TRX64-Ultimate-Kawari/releases/tag/v0.2.2), tag on edfc854 (the code of
  c14cec9). Tag run 47521944600 green: the bitstream from the cache (`c64uk-653ba26b988e3fe8`), 3 of 42 benches run (the three of
  `ci/sims.red`, reported), the cache saved; pre-release `uk-v0.2.2-edfc8548` checked and published by `tools/release_trx64uk.sh`
  (four files). SHA-256 of `trx64uk.cor` d7b534e94cae82ef11e6a4886c90c6477ca935d08f2f8b88c6f95a7ca09fda7e, 3,632,538 bytes; sent to
  MultiCore for its 0.3.0 RC3 pin.
- 2026-12-07: Alex: both repositories release ("Beide repos machen einen RElease, semVer zählt"): K6 adds a feature (the board's buttons,
  TRX64U-MultiCore issue 265), so v0.3.0, the content of `uk-main-fae756cd` (K5, K6); TRX64-Ultimate releases its U33. README's status
  names v0.3.0 before the tag.
- 2026-12-07: release v0.3.0 (https://github.com/Jondalar/TRX64-Ultimate-Kawari/releases/tag/v0.3.0), tag on 18f787f. Tag run
  47916352605 green: the bitstream from the cache (`c64uk-778beda1d4d81465`, K6's), Vivado not started, the benches green; pre-release
  `uk-v0.3.0-18f787fa` checked and published by `tools/release_trx64uk.sh` (four files). SHA-256 of `trx64uk.cor`
  3bf4162e2d86bd209967269635a37cc30937a881bf82e4740bc24e625fd56a49, 3,668,602 bytes.
- 2026-12-09: K8 (`docs/specs/K8-kawari-upstream-sync.md`): Kawari on upstream's `main` b1ee5d7 (after v1.20), the 29 patches rebased
  one by one; patch 23 declares `lumacode_p1/p2` before their use, so the bench `kw_eeprom` elaborates again: PASS in CI (run
  48405069964) and out of `ci/sims.red`. Red and listed: `pixlayer`, `hdmi_timing`.
- 2026-12-15: SDK pinned to MultiCore's release `sdk-0.6.3` (their T303, one release per SDK version; commit 4bcf94c0), after the dev build
  `sdk-0.6.3-c76404e7`: the same version, new API headers (`tour.h`, `coretour.h`, T299) and base (`board.power_cycle`, `board.power_off`
  of every core, T305), base API 4.1 and ABI major 4 as before (Alex: "das SDK ist erneuert ... aktualisieren und einmal bauen"). Run
  49540968586: everything green but the emulator's ops check: the new base exports 15 lines the golden lacked and 5 changed (`board.power_cycle`,
  `board.power_off`, `mouse.mode`, `avcolour.apply`, `drive.put_rom1571`, `drive.create`/`drive.save` with d71/g71, `sectors.*` unit 0-2,
  states `drive.suggest.*71`, `hw.drive_a`). `base/ops_trx64u.txt` is that run's list (artifact `emu-trx64uk`).
- 2026-12-21: SDK 0.7.0 of `trx64-mc/sdk-foundation` (base 4.5, commit e626fd47; MultiCore T334 D2/D3: the SDK moved there, MultiCore
  publishes none any more), with K14 step 2 (Alex: "Ja"). `sdk.pin` names the repository (`sdk_repository`), `fetch_sdk.sh --release`
  reads it. What 0.6.4-0.7.0 change for us: `sdk.pin`'s header; the golden gains the base's `config.load_job` only.
- 2026-12-23: SDK 0.7.5 of `trx64-mc/sdk-foundation` (commit ee5c8b1c, base 4.5, API headers as 0.7.0's) for K15: the drive library's "Drive
  model" (`drive.set_model`, MultiCore T332 D3). The golden gains `drive.set_model` and K15's two row operations.
- 2026-12-15: the install documents say MultiCore only (TRX64-Ultimate issue 40; Alex via MultiCore; wording from TRX64U-FW's PR #41
  there, core name `trx64uk`, MultiCore manual 11.3): `INSTALL.md` rewritten (MultiCore's installer for the first installation, copy
  `trx64uk.cor` to `/SD/cores/`, `.txu` + U for MultiCore, R for the way back; no `.cfw` of this repository), `CONTRIBUTING.md`
  (release = trx64uk and MultiCore version, no backup files), `README.md`, the issue templates, a banner on every page of the inherited
  manual and wiki copy (`docs/manual/`, `docs/wiki/`), the manual's "Run Update" row removed (092db31, `[skip ci]`). Q7 stays open.
  Then the code (Alex via TRX64U-FW: "das muss raus, das ist doch nur app"; as TRX64-Ultimate c3aa0b3): the file browser's "Run update"
  on a `.cfw` is gone: `base/cfwrun.cc` (op `update.run_record`, MultiCore T239.3 P2-1), its `[[filetype]]` in `base/menu.toml`, its
  row in `base/lib_trx64u.cc`, `trx64u_ops.h`, `base/ops_trx64u.txt` (the emulator's ops check) and `app/toml_b.toml`'s sources.
- 2026-12-14: release v0.3.1 (Claude tags and releases, Alex: "DU bist der git operator"): tag on `dd512bd`, tag run 49393936865 green
  (benches tier 2: `slot` 1817 s, `pixlayer` known red but listed), pre-release `uk-v0.3.1-dd512bdd`, the GitHub release `v0.3.1` by
  `tools/release_trx64uk.sh` (four files). SHA-256 of `trx64uk.cor` 93b9c82552ff5b527f7e83a62c654f2049e6cd52b6b2b554f61d3e5350449b89,
  3,661,250 bytes. Brings K8 (Kawari `main` b1ee5d7: enhanced sprites, #45, #49), issue 1, K9. In the registry as trx64uk 0.3.1 (K10).
- 2026-12-13: issue 1 (enver-haase): a 6510 write to `$00`/`$01` goes into the CPU's port and does not drive the data bus, but
  RAM underneath is written with what the bus holds from phi1, the VIC-II's last fetch (VICE `zero_store()`; testprogs
  `general/ram0001/test1.prg`, `general/fuxxortest/ef2-inst4a.prg`). Ours wrote the CPU's byte (`c64_bus_arbiter.v` `ram_din =
  cpu_dout`). Fixed as TRX64-Ultimate's PR #30 (open there): `c64_top.v` gives the arbiter `cpu_port_wr` (a CPU write to
  `$0000`/`$0001`, no external DMA cycle); the arbiter then leaves the bus alone and RAM takes `last_bus`. Only the 1 MHz path: in
  turbo `c64_turbo.v` writes RAM through `c64_mem`'s port B and the CPU's byte lands there (Alex: "Turbo so lassen"). Bench: the
  turbo bench's `port01` (`t/port01.asm`, DEN off, phi1 bytes known as in T74's `openbus`): RAM `$0000`/`$0001` must hold a VIC
  byte after `STA $00`/`STA $01`, not the CPU's; turbo printed. Run 49113293814 green: bitstream `c64uk-6cc400dcfd44a494`
  (28,675 LUT, 87.96 %; WNS +0.009 ns), turbo bench PASS with `port01`'s 1 MHz check (the printed bytes stay in the runner's
  bench log), pre-release `uk-main-8012854b`. Board: open.
- 2026-12-27: board (Alex): the core tested several times with Randy's programs, Impossible Mission Kawari played. Asked whether K1.5, K1.6
  and K1.8 can be ticked off: "Alles ok, abhaken." The 1581, D26 and issue 1 were not part of the question and stay open.
