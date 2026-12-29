# Installing TRX64 Ultimate Kawari

TRX64 Ultimate Kawari does not install on its own. It is the core `trx64uk` of
[TRX64U-MultiCore](https://github.com/Jondalar/TRX64U-MultiCore): one file, `trx64uk.cor`, which MultiCore's host
starts on the C64 Ultimate (Artix-7 XC7A50T, or XC7A100T with the release's `trx64uk_100T.cor`). This repository builds no installer and no update file: no `.cfw`, no
`.ue2`, no updater.

Installing, updating and going back are MultiCore's, and its manual is the guide:
[TRX64U-MultiCore manual](https://github.com/Jondalar/TRX64U-MultiCore/blob/main/docs/manual/00-index.md).

## First installation (a board on the original firmware)

MultiCore's installer, `trx64host_update_<version>.ue2` or `.cfw`, is started from the file browser of the original
firmware (Commodore's or Gideon's). It writes MultiCore's host to the flash and copies the cores of its release to the
stick or the card:
[chapter 2, Installation](https://github.com/Jondalar/TRX64U-MultiCore/blob/main/docs/manual/02-installation.md).

## Starting TRX64 Ultimate Kawari

Copy `trx64uk.cor` from a [release of this repository](https://github.com/Jondalar/TRX64-Ultimate-Kawari/releases)
to `/SD/cores/`. A board with the XC7A100T takes `trx64uk_100T.cor` instead, stored there as `trx64uk.cor`, and needs MultiCore's host
0.4.0 or later; the host refuses the file of the other FPGA. The boot menu of MultiCore's host lists the cores; this is the C64 core `trx64uk`:
[chapter 4, Boot menu](https://github.com/Jondalar/TRX64U-MultiCore/blob/main/docs/manual/04-boot-menu.md),
[11.3, TRX64 with the VIC-II Kawari](https://github.com/Jondalar/TRX64U-MultiCore/blob/main/docs/manual/11-cores.md#113-trx64-with-the-vic-ii-kawari-trx64ukcor).

The core keeps its own folder `/SD/cores/trx64uk/` (ROMs, settings, saves). The C64 and 1541 ROMs go to
`/SD/cores/trx64uk/roms/`; the ROM dialog asks for them at the first start:
[chapter 12, ROMs](https://github.com/Jondalar/TRX64U-MultiCore/blob/main/docs/manual/12-roms.md).

## Updating

- **The core:** copy the `trx64uk.cor` (XC7A100T: `trx64uk_100T.cor`, as `trx64uk.cor`) of the new release over the one in `/SD/cores/`. Its folder stays.
- **MultiCore:** a board that runs MultiCore is updated with the `.txu` of a MultiCore release: F3 (File Browser),
  select the `.txu`, press **U** and follow the screen:
  [9.3, Update](https://github.com/Jondalar/TRX64U-MultiCore/blob/main/docs/manual/09-update-restore-package.md#93-update-u).

## Going back

Another core, `trx64u` (TRX64 Ultimate) among them, is a choice in the boot menu. Back to the original firmware with
**R** on Commodore's or Gideon's `.cfw`/`.ue2`, and the other ways back:
[chapter 14, Recovery and the way back](https://github.com/Jondalar/TRX64U-MultiCore/blob/main/docs/manual/14-recovery-and-way-back.md).

## Before MultiCore

This repository started from TRX64 Ultimate (7ccd48d), which up to its release 0.3.1 was a firmware of its own with its
own updater (`trx64_update_<commit>_<date>.cfw` / `.ue2`, **Run Update** in Gideon's file browser). That line is no
longer built, and its update files are not supported. TRX64 Ultimate Kawari never had it: every release of it is a
`.cor`. A board still on that firmware goes back to the original firmware first and then installs MultiCore as above.
