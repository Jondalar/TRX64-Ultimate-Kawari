# K11 — JiffyDOS: the switch "ROM set" (Standard / JiffyDOS) with the person's own KERNAL and drive ROMs (MultiCore T185's form)

**Status:** 🔨 spec, questions open (2026-12-15).
**Repo:** TRX64-Ultimate-Kawari: `software/trx64uk/base/` (`trx64u_ops.cc`, `menu.toml`, `lib_trx64u.cc`, `trx64u_ops.h`, `ops_trx64u.txt`),
`software/trx64uk/tools/emu_ops.py` (the emulator test), the docs. No gateware change: the ROMs go in through the operations that put them today.
**Number:** K11 (registry: the TODO table in `TODO.md`).
**Source (read only):** TRX64U-MultiCore T185 (`docs/specs/done/T185-c128-jiffydos.md`: the C128 core's "ROM set", D1-D5) and T182 D5 (the
C64-with-SuperCPU core's JiffyDOS setting, `cores/c64scpu/app/lib/drive_rom_pick.h`).

Open (one line, as in the TODO table): question Q2, the build, board test with Alex's kit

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

## 2. Design (proposed)

- Rows (stored in `trx64uk.cfg`, as every setting):
  - F5 > C64 > Machine, after "Char ROM": **"ROM set"** (Standard / JiffyDOS, default Standard) and **"JiffyDOS Kernal"** (a file of the ROM
    folder of 8 KB, empty = none; the pick list as "Kernal ROM"'s).
  - F5 > C64 > Drive extras, after "ROM for 1581 mode": **"JiffyDOS 1541 ROM"** (16 or 32 KB) and **"JiffyDOS 1581 ROM"** (32 KB), empty = none.
- F3 (as "Set as 1541 ROM"): on an 8 KB file "Set as JiffyDOS Kernal"; on a `.rom` / `.bin` of 16 or 32 KB "Set as JiffyDOS 1541 ROM", of
  32 KB "Set as JiffyDOS 1581 ROM": the file is copied into the ROM folder and its name stored in the row.
- Standard is the default and stays it until the person changes it (Alex, MultiCore T185 D4: "NEVER JiffyDOS or the like as the default at
  boot ... only 'stock'"). No hint while the set is Standard (T185 D5).
- `fx_roms`: the KERNAL is the "JiffyDOS Kernal" file when the set is JiffyDOS and the file passes the check, else what "Kernal ROM" says.
  BASIC and Char are not touched. `fx_drive_misc`: per type, the "JiffyDOS <type> ROM" file when the set is JiffyDOS and one is selected, else
  "ROM for <type> mode". "Reload ROMs, reset" (`op_after_roms`) follows the same choice.
- The check of a file (T185's checks for a C64 part): the size; a KERNAL's reset vector (`$FFFC`) points into `$E000-$FFFF`; a drive ROM's
  reset vector points into its ROM. A refused file: the normal ROM of that role, and the line names file and reason.
- When the change takes effect: Q2.
- The turbo: no change. `cores/icepi/c64_turbo.v:313-327` already gives the CPU the 1 MHz cadence for 100 PHI2 cycles after each change of a
  serial line the CIA 2 drives (`IEC_WIN`), for the KERNAL's own loops. JiffyDOS's timed parts start with such a write of the C64 (a byte
  takes some 60 cycles), so it should hold with the turbo on as well; S6 proves it on the board, and a failure there comes back as a question.

## 3. Questions (Alex, one at a time)

- Q1 (2026-12-15, not asked): the turbo. Not a question after reading the turbo's IEC window (§2); S6 on the board decides.
- Q2. When the switch takes effect: at once (ROMs in, the machine restarts) or at the next restart (MultiCore T185 D3)?

## 4. Scenarios and tests

| # | Solves | Scenario | Test | Where |
|---|---|---|---|---|
| S1 | P5 | Standard: the KERNAL the C64 reads (`$E000-$FFFF`) and drive A's ROM are the ones of today | emulator test | `emu_ops.py` (lane core:trx64uk step 12) |
| S2 | P1 | JiffyDOS with a test KERNAL (the normal one with a marker byte, made by the test; no JiffyDOS file in CI): the C64 reads the marker; back to Standard: the normal KERNAL | emulator test | `emu_ops.py` |
| S3 | P3 | JiffyDOS with test drive ROMs: drive A's ROM is the selected one of its type; without one, the normal ROM | emulator test (the read-back path of the drive ROM to be found in the build) | `emu_ops.py` |
| S4 | P2/P4 | a KERNAL of the wrong size or reset vector is refused, the line says so, the machine runs on the normal KERNAL | emulator test (planted wrong file) | `emu_ops.py` |
| S5 | P1-P3 | `LOAD"$",8` and a program load with JiffyDOS on both sides, faster than Standard; the 1581 too | board (Alex's own kit) | board session |
| S6 | §2 turbo | S5 with "Turbo control" on (Manual, the highest speed) | board (Alex's own kit) | board session |

## 5. Status and history (newest first)

- 2026-12-15: spec written from the code (`trx64u_ops.cc` `fx_roms`, `rom_store`, `fx_drive_misc`, `menu.toml` rows) and MultiCore's T185 / T182.
