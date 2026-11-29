# TRX64 Ultimate Kawari (trx64uk)

A second C64 core for the Commodore 64 Ultimate (Artix-7 XC7A50T): the C64 of
[TRX64 Ultimate](https://github.com/Jondalar/TRX64-Ultimate) with the VIC-II of
[Kawari](https://github.com/randyrossi/vicii-kawari) v1.20 and its extensions (80 columns and the other hires modes, the
programmable palette, the blitter, the math registers, the co-processor), built as `trx64uk.cor`, a large core of the
[MultiCore](https://github.com/Jondalar/TRX64U-MultiCore) SDK, so it can sit beside `trx64u.cor` on the same machine.

To make room for Kawari's extensions this core leaves out TRX64 Ultimate's monitor and Timewarp ring, and whatever else the
measurements say has to go (decided one part at a time).

**Status:** started 2026-11-29. The tree is TRX64 Ultimate's branch `u24-c64re` (7f1ceeb), renamed to this core; nothing of Kawari
v1.20 or its extensions is built yet. The plan, the decisions and the open questions: [docs/specs/K1-kawari-core.md](docs/specs/K1-kawari-core.md);
the list: [TODO.md](TODO.md).

`BUILD.md`, `INSTALL.md`, `docs/manual/` and the other inherited documents still describe TRX64 Ultimate; they are rewritten or
dropped as this core takes shape (K1 Q7).

## More

- Where it comes from: [docs/handover/](docs/handover/HANDOVER.md); origin of every gateware block: [PROVENANCE.md](PROVENANCE.md)
- Licences: [LICENSING.md](LICENSING.md)
- Thanks: [THANKYOU.md](THANKYOU.md)
