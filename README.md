# TRX64 Ultimate Kawari

A second C64 core for the Commodore 64 Ultimate (Artix-7 XC7A50T): the C64 of [TRX64 Ultimate](https://github.com/Jondalar/TRX64-Ultimate)
with Randy Rossi's [VIC-II Kawari](https://github.com/randyrossi/vicii-kawari) v1.20 and its extensions instead of the plain VIC-II.

It comes as `trx64uk.cor`, a core for my [MultiCore project](https://github.com/Jondalar/TRX64U-MultiCore), and sits beside
`trx64u.cor` (TRX64 Ultimate) on the same machine: you pick the C64 you want when you start it.

Please be aware: *BY RUNNING MultiCore ON YOUR C64U YOU ARE LEAVING THE WARRANTY SPACE OF COMMODORE & Gideon* !!! This is a choice you make.
I will by no means be responsible for a bricked board! If you want to be safe, get a USB Blaster or FT232H device.

# Why a second core

Kawari's extensions need room in the FPGA: video RAM in block RAM, the blitter, the math unit, the co-processor. TRX64 Ultimate's C64 fills
the XC7A50T to almost 90 % already. So this core is a fork that leaves out TRX64 Ultimate's reverse-engineering parts (the monitor and the
Timewarp ring) to make that room, and TRX64 Ultimate stays as it is.

## What it is going to have

Nothing of this is built yet (see Status).

- **Kawari v1.20's extensions**: 80 columns and the other hires modes, video RAM in block RAM (64 KB), the programmable RGB palette and
  lumas, the enhanced multicolor mode, the blitter, the 16-bit math registers and the 6502 co-processor.
- **On HDMI and on the A/V port**, hires modes included.
- **A real VIC-II for every other program**: a program that knows nothing of Kawari sees a 6569/6567; the extensions stay hidden until a
  program unlocks them.
- **Kawari's own tools**: the Kawari utility disk and demo disk run as on a Kawari board; the settings survive a power cycle.
- **The rest of TRX64 Ultimate's C64**, as far as the room allows: what has to go besides the monitor and the ring is decided part by part
  after the first builds.

## Status

Started 2026-11-29. Today the tree is TRX64 Ultimate (branch `u24-c64re`) renamed to this core, with its own pipeline; the first bitstream
build is running. Kawari v1.20 and its extensions come next. Plan, decisions and open questions:
[docs/specs/K1-kawari-core.md](docs/specs/K1-kawari-core.md); the list: [TODO.md](TODO.md).

`BUILD.md`, `INSTALL.md`, `docs/manual/` and the other inherited documents still describe TRX64 Ultimate; they get rewritten as this core
takes shape.

## More

- Where it comes from: [docs/handover/](docs/handover/HANDOVER.md); origin of every gateware block: [PROVENANCE.md](PROVENANCE.md)
- Licences: [LICENSING.md](LICENSING.md) (Kawari is GPL-3.0)
- C64 Reverse Engineering (C64RE), which TRX64 Ultimate serves: https://github.com/Jondalar/C64ReverseEngineeringMCP
- Thanks: [THANKYOU.md](THANKYOU.md), and to Randy Rossi for Kawari and m1nl for its icepi-zero port
