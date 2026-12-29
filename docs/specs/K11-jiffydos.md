# K11 — JiffyDOS: the switch "ROM set" (Standard / JiffyDOS) with the person's own KERNAL and drive ROMs (MultiCore T185's form)

**Status:** 🔨 built, CI green (emulator test S1-S4, S7); board test open (2026-12-16).
**Repo:** TRX64-Ultimate-Kawari: `software/trx64uk/base/` (`trx64u_ops.cc`, `menu.toml`, `lib_trx64u.cc`, `trx64u_ops.h`, `ops_trx64u.txt`),
`software/trx64uk/tools/emu_ops.py` (the emulator test), the docs. No gateware change: the ROMs go in through the operations that put them today.
**Number:** K11 (registry: the TODO table in `TODO.md`).
**Source (read only):** TRX64U-MultiCore T185 (`docs/specs/done/T185-c128-jiffydos.md`: the C128 core's "ROM set", D1-D5) and T182 D5 (the
C64-with-SuperCPU core's JiffyDOS setting, `cores/c64scpu/app/lib/drive_rom_pick.h`).

Open (one line, as in the TODO table): board test with Alex's kit (S5, S6)

## 1. Origin and problem

Alex, 2026-12-15: "Kannst du bitte Jiffy dos support einbauen?", then "ja mach das volle programm bitte. mit schalter usw".

What the code does today: F5 > C64 > Machine "Kernal ROM" takes any 8 KB file of the ROM folder (`trx64u_ops.cc` `fx_roms`, `rom_choices`), and
F3 on a `.rom` "Set as 1541 ROM" / "Set as 1581 ROM" stores a drive ROM per type (`rom_store`, rows "ROM for 1541 mode" / "ROM for 1581 mode",
`fx_drive_misc`). So JiffyDOS works by hand today, if at all, with two separate changes and two more to go back. The fast reset patch leaves a
JiffyDOS KERNAL alone: it is written only over the original bytes at `$FD6C` (`trx64u_ops.cc:97`, `:108`). The drive is Gideon's 1541 in the
gateware (its own 6502 and VIAs on the IEC bus), JiffyDOS needs ATN, CLOCK and DATA only. Not tried on the board.

- **P1 ROM choice:** one setting, "ROM set" = Standard / JiffyDOS, decides the KERNAL and drive A's ROM together.
- **P2 The files:** the person's own; selected explicitly, never searched, nothing shipped (no ROM in the repository, a `.cor` or a release).
- **P3 Drive ROM:** with JiffyDOS drive A takes the JiffyDOS ROM of its type (1541, 1581) when one is selected, its normal ROM otherwise.
- **P4 Missing parts:** JiffyDOS chosen but the KERNAL file missing or refused: the machine starts on the normal KERNAL and the line says why.
- **P5 No harm to Standard:** with "Standard" every ROM is the one of today ("Kernal ROM", "ROM for 1541/1581 mode").

## 2. Design (built)

- Rows (stored in `trx64uk.cfg`, as every setting), F5 > C64, a group of their own **JiffyDOS** between Machine and Drive A
  (`menu.toml`): **"ROM set"** (Standard / JiffyDOS, default Standard, `when = "reset"`, apply `c64.fx_romset`), **"JiffyDOS Kernal"** (8 KB),
  **"JiffyDOS 1541 ROM"** (16 or 32 KB) and **"JiffyDOS 1581 ROM"** (32 KB). Since K14 step 2 the three are file rows (the file selector, "No
  file" = empty; their operations `c64.set_jiffy_kernal`, `drive.set_jiffy_rom`, `drive.set_jiffy_rom1581` check the file and keep its path);
  before, texts with the pick lists `c64.roms_jiffy`, `drive.roms_jiffy1541`, `drive.roms_jiffy1581`. Since K15 a fourth, **"JiffyDOS 1571 ROM"**
  (32 KB, `drive.set_jiffy_rom1571`), for drive A as a 1571.
- **When (D1):** every choice takes effect at the next reset. "ROM set" is `when = "reset"`: the base shows its ring beside the name and the
  legend "A ring beside a name: the value is used from the next reset" (`menuctl.cc` `row_reset`, T187 D9), says "(takes effect at the next
  reset)" when it is set, and runs its apply at the start and at the menu's Reset with the machine held (`boot.cc` `boot_cold_reset`,
  `boot_apply_settings`). That apply takes the set and the three file rows into force (`jiffy_set`, `jiffy_file`); everything reads those,
  so a live apply of another row ("Kernal ROM", the drive rows) does not take a new choice in early. The file rows' operations put nothing
  into the machine (K14 step 2; before, texts whose apply `c64.fx_jiffy_file` did nothing). A warm reset and the C64's own reset button
  change nothing.
- The row **"In use"** (state `c64.jiffy`), hidden while Standard is in force and chosen (`hide` on `c64.jiffy_std`, no hint, T185 D5): per
  role "JiffyDOS", "stock" (no file selected) or "stock (refused)", e.g. `Kernal JiffyDOS, 1541 JiffyDOS, 1571 stock, 1581 stock` (the 1571 since K15), then what the next
  reset changes ("; Standard at the next reset", "; new files at the next reset"; "JiffyDOS at the next reset" while Standard is in force).
  It is there because the base drops an apply's message (`ops_set`); the reason of a refusal goes to the log (`[k11] ...`).
- F3: "Set as JiffyDOS Kernal" (key J, a `.bin` of 8 KB and a `.64c`), "Set as JiffyDOS 1541 ROM" (key Y, a `.bin` / `.rom` of 16 or 32 KB),
  "Set as JiffyDOS 1581 ROM" (key Z, a `.bin` / `.rom`; record 6 takes 16 sizes in all, so the operation checks the 32 KB): the file is
  checked, copied into `/flash/roms` and its name stored in the row (`jiffy_store`; where `/flash` is not writable its own path is stored);
  it runs from the next reset. Since K14 (2026-12-17): nothing is copied, the row stores the file's path, and a bare name is a file of the
  core's own roms folder. Since K14 step 2: F3's operation is the row's own, so a KERNAL without reset vector is refused there too.
  Since K15: "Set as JiffyDOS 1571 ROM" (key X, a `.bin` / `.rom`, no size_in as the 1581's).
- Standard is the default and stays it until the person changes it (Alex, MultiCore T185 D4: "NEVER JiffyDOS or the like as the default at
  boot ... only 'stock'"). No hint while the set is Standard (T185 D5).
- `fx_roms`: the KERNAL is the "JiffyDOS Kernal" file when the set is JiffyDOS and the file passes the check, else what "Kernal ROM" says.
  BASIC and Char are not touched. `fx_drive_misc` (`drive_jiffy`): per type, the "JiffyDOS <type> ROM" file when the set is JiffyDOS and it
  passes, else "ROM for <type> mode" (back from a JiffyDOS file that row's file or the built-in one goes in again). `machine.reload_roms`
  (`op_after_roms`; no menu row since K17) follows the same choice.
- The check of a file (`rom_ok`, `rom_read_checked`): the size; the reset vector (`$FFFC`, the image's last 4 bytes but 2) points into the
  image's place at the top of the 64 KB (`$E000` for 8 KB, `$C000` for 16 KB, `$8000` for 32 KB). A refused file: the normal ROM of that role.
- The start: the base runs every setting's apply before it releases the machine (`boot.cc` `boot_finish`, `boot_apply_settings`), and after a
  restart `machine.after_roms` first, so a stored JiffyDOS is in before the C64 starts.
- The turbo: no change. `cores/icepi/c64_turbo.v:313-327` already gives the CPU the 1 MHz cadence for 100 PHI2 cycles after each change of a
  serial line the CIA 2 drives (`IEC_WIN`), for the KERNAL's own loops. JiffyDOS's timed parts start with such a write of the C64 (a byte
  takes some 60 cycles), so it should hold with the turbo on as well; S6 proves it on the board, and a failure there comes back as a question.

## 3. Questions (Alex, one at a time)

- Q1 (2026-12-15, not asked): the turbo. Not a question after reading the turbo's IEC window (§2); S6 on the board decides.
- Q2 (answered, D1). When the switch takes effect: at once (ROMs in, the machine restarts) or at the next restart (MultiCore T185 D3)?
- **D1 (Alex, 2026-12-16):** "dann c128 verhalten ja. denk an den Kringel im UI für 'wirkt erst nach Reset'": at the next reset, as the C128
  core (T185 D3), with the base's ring. Before, the same question for Gideon's firmware: its menu row "Kernal ROM" takes effect at the next
  "Reboot C64" (`c64.cc` `effectuate_settings` loads no ROM, `init_system_roms` runs at `init_cartridge` / `start_cartridge`; a plain Reset
  keeps the ROM), its F3 "Set as Kernal ROM" loads at once without a reset (`set_rom_config`), a drive ROM change at once with a drive reset
  (`c1541.cc` `set_drive_type`); MultiCore's SuperCPU core (`c64scpu.cc` `op_set_jiffy`) switches live, its C64 side at the SuperCPU's reset.

## 4. Scenarios and tests

| # | Solves | Scenario | Test | Where |
|---|---|---|---|---|
| S1 | P5 | Standard: the KERNAL the C64 reads (`$E000-$FFFF`) and drive A's ROM are the ones of today | emulator test | `emu_ops.py` (lane core:trx64uk step 12) |
| S2 | P1 | JiffyDOS with a test KERNAL (the normal one with a marker byte, made by the test; no JiffyDOS file in CI): the C64 reads the marker; back to Standard: the normal KERNAL | emulator test | `emu_ops.py` |
| S3 | P3 | JiffyDOS with test drive ROMs: drive A's ROM is the selected one of its type; without one, the normal ROM | emulator test (the drive's own `M-R` over the bus, a two-line BASIC program) | `emu_ops.py` |
| S4 | P2/P4 | a KERNAL of the wrong size or reset vector is refused, the line says so, the machine runs on the normal KERNAL | emulator test (planted wrong file) | `emu_ops.py` |
| S7 | D1 | a choice (set, file, F3) changes nothing until the menu's Reset, also when another row's apply runs in between; "In use" says what comes; after the Reset it runs | emulator test (`PUT /v1/machine:reboot`, the menu Reset's operation) | `emu_ops.py` |
| S5 | P1-P3 | `LOAD"$",8` and a program load with JiffyDOS on both sides, faster than Standard; the 1581 too | board (Alex's own kit) | board session |
| S6 | §2 turbo | S5 with "Turbo control" on (Manual, the highest speed) | board (Alex's own kit) | board session |

## 5. Status and history (newest first)

- 2026-12-16: CI run 49746165097 (d13ddfc) green: lint tree / core:trx64uk, the emulator job with every k11 line ok and the list
  0 / 0; pre-release `uk-main-d13ddfc4`.
- 2026-12-16: D1 built: "ROM set" `when = "reset"`, the set and files in force taken at the reset (`fx_romset`), the file rows' apply
  `c64.fx_jiffy_file` (nothing), "In use" with what the next reset changes, the test around the Reset (S7). Local run on the packed `.cor`:
  S1-S4 and S7 ok, the list 0 / 0; menusim shows the ring beside "ROM set" and the legend. Measured on the way: (1) a text setting ignores
  `when` (descrec), so the first try with `when = "reset"` on the file rows took a new file at once; (2) ue2emu takes a new drive ROM only
  at a drive reset that starts after the put (c64-bridge `drive.rs` `update`), and the menu's Reset holds the drive in reset ("Resets when
  C64 resets") from before the put to the release, so in the emulator the old ROM ran on; the test resets the drive once after the
  machine's Reset. The board's drive runs from the DDR window and needs no such step; S5 shows it (an emulator deviation, not changed here).
- 2026-12-15: built (`trx64u_ops.cc`, `menu.toml`, `lib_trx64u.cc`, `trx64u_ops.h`, `ops_trx64u.txt`, `emu_ops.py` `k11_checks`). Local run of
  `emu_ops.py --check` on the packed `.cor` (SDK 0.6.3, bitstream `c64uk-6cc400dcfd44a494`): S1-S4 ok (KERNAL `$E4B7` and drive `$FF80` stock
  under Standard, the markers under JiffyDOS, a KERNAL without reset vector refused by the row and by F3, back to Standard stock again), the
  list 0 missing / 0 extra. Measured on the way: the 1541 sums its ROM at power-on and stays off the bus with a wrong sum (DEVICE NOT PRESENT),
  so the test pays the marker back in the filler (`k11_sum`). `ci/lint.sh tree` and `core:trx64uk` ok; menusim (F5 > C64) shows the group.
- 2026-12-15: spec written from the code (`trx64u_ops.cc` `fx_roms`, `rom_store`, `fx_drive_misc`, `menu.toml` rows) and MultiCore's T185 / T182.
