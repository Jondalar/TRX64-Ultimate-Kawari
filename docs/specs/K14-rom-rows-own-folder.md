# K14 — ROM rows: the core's own roms folder (port of TRX64-Ultimate U45)

**Status:** 🔨 step 1 built 2026-12-17 on `main` 3ca014b (TRX64-Ultimate's U45 step 1, their PR #50, issue #48), our 1581 rows on top;
CI run 50151057548 green (S1-S3), pre-release `uk-main-3ca014b2`; open: the board test (S4), step 2 (#49, the file selector) with the SDK
release that carries a text write for a library (D7).
**Repo:** TRX64-Ultimate-Kawari: `software/trx64uk/base/trx64u_ops.cc`, `menu.toml` and `desc.toml` (comments),
`software/trx64uk/tools/emu_ops.py` (`k14_checks`, `k11_checks`), `docs/specs/K11-jiffydos.md`, `docs/manual/04-settings.md`, this spec,
`TODO.md`.
**Number:** K14 (registry: the TODO table in `TODO.md`).
**Source (read only):** TRX64-Ultimate `integration`, PR #50 (merged 2026-12-17, 4f002b6), code commit befb7cbf, spec
`docs/specs/U45-rom-rows-own-folder.md` (D1-D7). Sent by TRX64U-FW on 2026-12-17.

Open (one line, as in the TODO table): board test (S4); step 2 with the SDK's text write (#49)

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
- **D4 F3.** "Set as 1541 ROM", "Set as 1581 ROM" and "Set as JiffyDOS Kernal / 1541 / 1581 ROM" check the file and store its path through
  `settings.set`, which takes at most 63 characters (SDK `settings_ops.cc` `set_args`): a longer path is refused with the reason, the row
  unchanged. Nothing is copied. "Set as 1581 ROM" checks the 1581's size (32 KB); before, it took 16 KB as well.
- **D7 Two steps** (Alex, 2026-12-17, TRX64-Ultimate U45 D7): SDK 0.6.3 gives a library no way to keep a file row's path, so the rows stay
  `text = true` with `pick` and "Enter manually" stays. Step 2 (#49: the rows become file rows, `file = true`, with the SDK's file selector)
  follows TRX64-Ultimate's step 2 when MultiCore has published an SDK whose settings group writes a text and the pin has moved.
- Not changed: F3 "Load Kernal" (this session only), the ROM set, the `[[rom]]` names of the start, the rows' keys, the operations and
  states (the golden `ops_trx64u.txt` is unchanged).

## 3. Our rows beyond TRX64-Ultimate's

The lists of "ROM for 1581 mode" (`drive.roms_1581`) and "JiffyDOS 1581 ROM" (`drive.roms_jiffy1581`) name the roms folder's 32 KB files.
`drive_rom_row` (the 1541 and 1581 rows of `fx_drive_misc`) reads a bare name there; a bare name without a roms folder puts the type's
built-in ROM back. `rom_store` serves both F3 actions with the type's sizes from `drive_roms[]`.

## 4. Checks

| # | What | How |
|---|---|---|
| S1 | lint, the app's build and link | CI run (lane core:trx64uk) |
| S2 | the ops golden: no operation or state comes or goes | `base/ops_trx64u.txt`, emulator test |
| S3 | the eight lists name the roms folder's files of their sizes; "Kernal ROM" and "ROM for 1541 mode" by bare name; F3 "Set as 1541 ROM" refuses an 8 KB file and a 73-character path, keeps a right file's path, the drive runs it; F3 "Set as 1581 ROM" refuses a 16 KB file and keeps a 32 KB file's path; JiffyDOS as K11 S1-S4 with the KERNAL by bare name and F3 "Set as JiffyDOS Kernal" storing the path | emulator test (`emu_ops.py` `k14_checks`, `k11_checks`) |
| S4 | a file in the core's roms folder on the board offered and chosen in each row; K11 S5 and S6 with the JiffyDOS files there | board (Alex) |

Not covered by the emulator: a core without its `.cor` (the test starts it from the `.cor`); the 1581's ROM in the drive (the test's drive
stays a 1541: the 1581 row is checked as the value it stores).

## 5. History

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
