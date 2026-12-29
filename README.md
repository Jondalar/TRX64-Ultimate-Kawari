# TRX64 Ultimate Kawari

**With Randy Rossi's [Kawari VIC-II](https://github.com/randyrossi/vicii-kawari) (v1.20), including its extensions.**

A second C64 core for the Commodore 64 Ultimate (Artix-7 XC7A50T, and since v0.4.0 the XC7A100T): the C64 of [TRX64 Ultimate](https://github.com/Jondalar/TRX64-Ultimate)
with Kawari in place of the plain VIC-II.

It comes as `trx64uk.cor`, a core for my [MultiCore project](https://github.com/Jondalar/TRX64U-MultiCore), and sits beside
`trx64u.cor` (TRX64 Ultimate) on the same machine: you pick the C64 you want when you start it. It runs only as a core of MultiCore,
not on its own: there is no stand-alone firmware, no `.cfw` and no `.ue2` of this repository. Installing: [INSTALL.md](INSTALL.md).

Please be aware: *BY RUNNING MultiCore ON YOUR C64U YOU ARE LEAVING THE WARRANTY SPACE OF COMMODORE & Gideon* !!! This is a choice you make.
I will by no means be responsible for a bricked board! If you want to be safe, get a USB Blaster or FT232H device.

# Why a second core

Kawari's extensions need room in the FPGA: video RAM in block RAM, the blitter, the math unit, the co-processor. TRX64 Ultimate's C64 fills
the XC7A50T to almost 90 % already. So this core is a fork that leaves out TRX64 Ultimate's reverse-engineering parts (the monitor and the
Timewarp ring) to make that room, and TRX64 Ultimate stays as it is.

## What it has

- **Kawari v1.20's extensions**: 80 columns and the other hires modes, video RAM in block RAM (64 KB), the programmable RGB palette and
  lumas, the enhanced multicolor mode, the blitter, the 16-bit math registers and the 6502 co-processor (a program starts it, as on a
  Kawari board).
- **On HDMI and on the A/V port**: both show Kawari's picture, the A/V port with Kawari's lumas, phases and amplitudes.
- **A real VIC-II for every other program**: a program that knows nothing of Kawari sees a 6569/6567; the extensions stay hidden until a
  program unlocks them.
- **Kawari's settings in the core's own settings file** (`trx64uk.cfg`): the Kawari utility (its EEPROM, emulated) and the core menu's
  page Kawari (F5 Video) edit the same values. Four chip models (6567R8, 6569R3, 6567R56A, 6569R1); the chip sets the video standard.
- **The joystick ports' POT lines**: paddles and a 1351 mouse in either port; a USB mouse acts as a 1351 in port 1.
- **The rest of TRX64 Ultimate's C64**: drive (a 1541, a 1571 or a 1581, K15), cartridge port, REU, UCI, the SID sockets and the turbo (its registers
  give way to Kawari's while a program has Kawari unlocked). Left out: the monitor, the Timewarp ring and the UDP video/audio streams.

## Status

**Maintained** (Alex, 2026-12-27; the core registry's entry says the same). Kawari's features run on the C64 Ultimate: tested several times with
Randy Rossi's programs, and Impossible Mission Kawari played.

Release v0.4.0 (2026-12-29; v0.3.1 2026-12-14, v0.3.0 2026-12-07, v0.2.2 2026-12-05, v0.2.1 2026-12-04, v0.2.0 2026-12-03, the first, v0.1.0, 2026-11-30). v0.4.0: a file
for the XC7A100T beside the XC7A50T's (not yet on a board with that FPGA), JiffyDOS, drive A as a 1571, the core's web page (MultiCore host 0.4.0). v0.3.0: the
board's three buttons (`UI_BUTTON`, K6, TRX64U-MultiCore issue 265): left and middle open the menu, right resets the C64; not yet tried on
the board. v0.2.2: paddles or a real 1351 in
port 1 read X and Y the right way round (v0.2.0 and v0.2.1 had them swapped), and the USB mouse's "Mouse sensitivity" starts at 1 (it was
8). v0.2.1 fixed the HDMI audio for strict screens (each IEC 60958 channel status block is 192 frames with one block start). On the board:
Elite in its Kawari version (25 fps) runs, Kawari demo 1's `ball.prg` shows its own colours with the turbo in the core, and the HDMI sound
plays with v0.2.1's fix. New in v0.2.0 and not yet tried on the board: every hires pixel on 576p / 480p, the 1581, the HDMI picture aligned again after a chip change or "Restart core" (now
a cold boot), and the POT lines. Two benches are known red (`pixlayer`, `hdmi_timing`).
Plan, decisions and open questions: [docs/specs/K1-kawari-core.md](docs/specs/K1-kawari-core.md); the list: [TODO.md](TODO.md).

`BUILD.md`, `docs/manual/`, `docs/wiki/` and the other inherited documents still describe TRX64 Ultimate; they get rewritten as this core
takes shape.

## More

- Installing, updating and going back (all through MultiCore): [INSTALL.md](INSTALL.md)
- Reporting a fault: [CONTRIBUTING.md](CONTRIBUTING.md)
- Where it comes from: [docs/handover/](docs/handover/HANDOVER.md); origin of every gateware block: [PROVENANCE.md](PROVENANCE.md)
- Licences: [LICENSING.md](LICENSING.md) (Kawari is GPL-3.0)
- C64 Reverse Engineering (C64RE), which TRX64 Ultimate serves: https://github.com/Jondalar/C64ReverseEngineeringMCP
- Thanks: [THANKYOU.md](THANKYOU.md), and to Randy Rossi for Kawari and m1nl for its icepi-zero port
