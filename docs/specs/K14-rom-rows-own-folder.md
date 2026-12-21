# K14 — ROM rows: the core's own roms folder (port of TRX64-Ultimate U45)

**Status:** 🔨 step 1 built 2026-12-17 on `main` 3ca014b (TRX64-Ultimate's U45 step 1, their PR #50, issue #48), our 1581 rows on top;
CI run 50151057548 green. Step 2 built 2026-12-21 (their PR #51, issue #49: the eight rows are file rows) on the SDK 0.7.0 of
`trx64-mc/sdk-foundation`, `main` b01e154: CI run 50747265521 green (S1-S3), pre-release `uk-main-b01e154a`; open: the board test (S4).
**Repo:** TRX64-Ultimate-Kawari: `software/trx64uk/base/trx64u_ops.cc`, `menu.toml` and `desc.toml` (comments); step 2 also
`trx64u_ops.h`, `lib_trx64u.cc`, `c64core.cc`/`.h` (`c64.set_rom` gone), `setlists.py`, `ops_trx64u.txt`, `software/trx64uk/sdk.pin` and
`fetch_sdk.sh` (the SDK's repository), `.github/workflows/matrix.yml` (the token of the SDK fetch), `software/trx64uk/tools/emu_ops.py`
(`k14_files`, `k14_checks`, `k11_checks`), `docs/specs/K11-jiffydos.md`, `docs/manual/04-settings.md`, this spec, `TODO.md`.
**Number:** K14 (registry: the TODO table in `TODO.md`).
**Source (read only):** TRX64-Ultimate `integration`, PR #50 (merged 2026-12-17, 4f002b6), code commit befb7cbf, spec
`docs/specs/U45-rom-rows-own-folder.md` (D1-D7). Sent by TRX64U-FW on 2026-12-17. Step 2: their PR #51 (merged 2026-12-18, 3efd3eac; commits
8446cc3, 5540199, b32f8de, c467a06), their spec §3 D8. Sent by TRX64U-FW on 2026-12-18.

Open (one line, as in the TODO table): board test (S4)

## 1. Origin

Alex, 2026-12-17, on the board with TRX64-Ultimate's core: JiffyDOS files in the core's own folder were not offered, the ROM rows listed
`/flash/roms`, and a file not in the list had to be typed. "Der TRX 64 Ultimate Core soll alles so machen wie die Nicht-Gideon-Cores ... ich
befürchte, es wird im Kawari Core genauso falsch sein." TRX64-Ultimate's issues #48 (the folder) and #49 (the selector). trx64uk has the same
rows and operations, and three more for the 1581 (checked 2026-12-17, `trx64u_ops.cc` before this change): `load_rom`, `rom_choices` and
`rom_path` read and list `/flash/roms`; `drive_rom_row` reads a bare name there; F3 "Set as 1541 / 1581 ROM" (`rom_store`) and "Set as
JiffyDOS Kernal / 1541 / 1581 ROM" (`jiffy_store`) copy the file into `/flash/roms`.

## 2. Design (TRX64-Ultimate's U45, our rows)

- **D1 (#48) The folder.** The core's own roms folder: `g_api->ctx->core_folder("roms")` (SDK 0.6.3 `svc_ctx.h`), `<dir>/<name>/roms` for
  `<dir>/<name>.cor`, the one folder in which the start finds `desc.toml`'s `[[rom]]` files when the core runs from its `.cor` (MultiCore
  `romfind.cc` `list_roots`, T148 D2). Nothing in trx64uk reads, lists or writes `/flash/roms` any more. A row's value is a path; a value
  without `/` (a name from the list, a `.cfg` from before) is a name in that folder. Without a `.cor` (no roms folder) a bare name is no file:
  the role runs its built-in ROM (a JiffyDOS row: "stock (refused)") and the message says why.
- **D4 F3.** Step 1: "Set as 1541 ROM", "Set as 1581 ROM" and "Set as JiffyDOS Kernal / 1541 / 1581 ROM" check the file and store its
  path through `settings.set` (at most 63 characters). Step 2: every "Set as ..." (Kernal, BASIC and char ROM too) is the operation of its
  row with the file's path, which keeps up to 127 characters (`set_text`); a longer path is refused with the reason, the row unchanged.
  Nothing is copied. "Set as 1581 ROM" checks the 1581's size (32 KB).
- **D7 Two steps** (Alex, 2026-12-17, TRX64-Ultimate U45 D7): step 1 on SDK 0.6.3 kept the rows `text = true` with `pick` and "Enter
  manually"; step 2 (#49) followed when the SDK's settings group wrote a text (0.6.6, `set_text`) and the pin moved (Alex, 2026-12-21: to
  the SDK 0.7.0 of `trx64-mc/sdk-foundation`, then step 2).
- **D2, D3 (step 2, #49) File rows.** The eight rows are `file = true` (the SDK's setting kind 3): RETURN opens the file selector, "No file"
  clears the row, an empty row reads "Not selected" (the base's text). Each row has its own operation with one text argument `path`
  (`c64.set_kernal_rom`, `c64.set_basic_rom`, `c64.set_char_rom`, `drive.set_1541_rom`, `drive.set_1581_rom`, `c64.set_jiffy_kernal`,
  `drive.set_jiffy_rom`, `drive.set_jiffy_rom1581`; `trx64u_ops.cc` `rom_row`): the file is checked (size; a KERNAL and a drive ROM also
  the reset vector), a wrong one refused with the reason and the row unchanged, a right one's path (or "") kept with `settings.set_text`.
  Kernal, Basic, Char and the two drive rows act at once, the JiffyDOS rows at the next reset (K11). Gone: the pick lists (states
  `*.roms_*`), `c64.fx_roms`, `c64.fx_jiffy_file`, `drive.set_rom_store`, `drive.set_rom_store1581`, `c64.set_rom`. "Load settings" keeps a
  file row's text without running its operation (TRX64-Ultimate's D8): a bare name or a path from a `.cfg` comes into force at the next
  reset or drive reset, unchecked until then.
- Not changed: F3 "Load Kernal" (this session only), the ROM set, the `[[rom]]` names of the start, the rows' keys.

## 3. Our rows beyond TRX64-Ultimate's

"ROM for 1581 mode" and "JiffyDOS 1581 ROM" are file rows as the 1541's (32 KB, reset vector), with the operations `drive.set_1581_rom` and
`drive.set_jiffy_rom1581`. `drive_rom_row` (the 1541 and 1581 rows of `fx_drive_misc`) reads a bare name in the roms folder; a bare name
without a roms folder, an empty row and the old defaults "1541.rom" / "1581.rom" (a `.cfg` from before step 2) put the type's built-in ROM.

## 4. Checks

| # | What | How |
|---|---|---|
| S1 | lint, the app's build and link | CI run (lane core:trx64uk) |
| S2 | the ops golden: step 1 none came or went; step 2 the eight row operations in, the pick lists and the old operations out, the base's `config.load_job` (SDK 0.6.4) in | `base/ops_trx64u.txt`, emulator test |
| S3 | step 2: the eight rows empty at the start; each refuses a file of the wrong size and (KERNAL, drive ROMs) one without reset vector, the row unchanged; each keeps a right file's path; Kernal, BASIC and character ROM markers at once, the 1541's at the drive's next reset; "" clears each row and the built-in ROMs run; a bare name through the operation and from an old `.cfg` read in the roms folder; the old defaults "1541.rom" / "1581.rom" kept; REST `settings.set` refuses a 73-character path, F3 keeps it and refuses 141; F3 "Set as 1581 ROM" refuses 16 KB and keeps 32 KB; JiffyDOS as K11 S1-S4 (a KERNAL without reset vector reaches its row only from a `.cfg`) | emulator test (`emu_ops.py` `k14_checks`, `k11_checks`) |
| S4 | a file in the core's roms folder on the board offered and chosen in each row; K11 S5 and S6 with the JiffyDOS files there | board (Alex) |

Not covered by the emulator: a core without its `.cor` (the test starts it from the `.cor`); the 1581's ROM in the drive (the test's drive
stays a 1541: the 1581 row is checked as the value it stores).

## 5. History

- **2026-12-21:** CI run 50747265521 (b01e154) green: lint tree, core:trx64uk and bits (the SDK fetched from the foundation with the run's
  token), the app's build and pack, the emulator test: no `k14` or `k11` line wrong, the list 396 lines, none missing, none extra (S2).
  Pre-release `uk-main-b01e154a`. Vivado skipped (gateware key unchanged).
- **2026-12-21:** step 2 built (Alex: SDK 0.7.0 of the foundation, then step 2: "Ja"). TRX64-Ultimate's PR #51 by hand (`patch` took 18 of
  41 hunks; our 1581 rows and K names): `rom_row` and the eight operations, `rom_read_checked` with `vec`, `ROM_ROW_TEXT_MAX` 127, the pick
  lists and `rom_keep` / `rom_store` / `jiffy_store` / `fx_jiffy_file` / `c64_set_rom` gone, `menu.toml` file rows and F3 bindings,
  `setlists.py` leaves file rows out, the golden; `emu_ops.py` `k14_files` (BASIC and character ROM markers, drive ROMs without reset
  vector, a 141-character path, three `.cfg`) and `k14_checks` for eight rows. The SDK: `sdk.pin` 0.7.0 with `sdk_repository`
  `trx64-mc/sdk-foundation`, `fetch_sdk.sh --release` reads it; the Lint step and step 6 send the run's token (TRX64-Ultimate 5fb3c6b).
  Local: `fetch_sdk.sh --release` and `build.sh --check`, `build.sh` and `pack_cor.sh` with the bitstream of `uk-bit-c64uk-d159b49ad42570ba`
  (record 6's checks pass the file rows; `trx64uk.cor` 3,719,213 bytes), `emu_ops.py --check` in ue2emu: every `k14` line ok (62), every
  `k11` line ok (25), the list 396 lines, none missing, none extra; `ci/lint.sh tree` and `core:trx64uk` OK.

- **2026-12-17:** CI run 50151057548 (3ca014b) green: lint tree and core:trx64uk, the app's build, the emulator test (S1-S3): every `k14`
  line ok (the eight lists, "Kernal ROM" and "ROM for 1541 mode" by bare name, F3 "Set as 1541 ROM" refusing the 8 KB file and the
  73-character path, keeping the path, the drive running it, F3 "Set as 1581 ROM" refusing 16 KB and keeping the 32 KB file's path) and
  every `k11` line ok (the JiffyDOS KERNAL by bare name, F3 storing its path); the list 403 lines, 0 not in the golden (S2). Pre-release
  `uk-main-3ca014b2`.
- **2026-12-17:** step 1 built. `trx64u_ops.cc` as TRX64-Ultimate's befb7cbf (`rom_dir`, `rom_path`, `load_rom` with the path,
  `rom_choices` with the note "!No roms folder", `fx_roms`, `roms_and_drive`, `rom_keep`, `jiffy_store`, `fx_romset`), and `drive_rom_row`
  and `rom_store` for our 1541 / 1581 table. `emu_ops.py`: their `Bench`, `k11_files` with the roms folder, their checks as `k14_checks` with
  the 1581 lists and F3 "Set as 1581 ROM"; the module's docstring names the K11 and K14 checks (it named none). Comments fixed (`menu.toml`
  F3 and JiffyDOS rows, `desc.toml` ROM names), K11 §2 marked, the manual's ROM rows. Checks before the push: `clang++ -fsyntax-only` of
  `trx64u_ops.cc` against SDK 0.6.3's headers clean (a planted undefined call fails it), ruff (CI's rules) and `py_compile` clean. No local
  build or emulator run (no RISC-V toolchain or Docker on this Mac): S1-S3 are the CI run's.
