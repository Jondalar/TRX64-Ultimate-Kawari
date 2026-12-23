# Gap audit: what TRX64UK does not have of Gideon's Ultimate

> [!NOTE]
> **This list is open.** TRX64U (TRX64-Ultimate, the sister core) leaves the features of its own list out on purpose, to fit the chip and to
> stay a runtime for debugging and reverse engineering. Its gap audit names this core as the place where such features are welcome
> (Alex, 2026-12-23). So a row here is not a decision against the feature unless it says so: a pull request that builds one is welcome
> ([CONTRIBUTING.md](../CONTRIBUTING.md)). Rows marked **decided** are left out by a decision; talk to us in an issue before working on them.
>
> **How to read the table.** It lists only what is missing. What has been built is not in it. TRX64UK is a C64 core of the
> [TRX64U-MultiCore](https://github.com/Jondalar/TRX64U-MultiCore) line with the Kawari VIC-II; Gideon's application is the reference for what
> a C64 Ultimate owner expects.

## What TRX64UK does not have

Read from the code on 2026-12-23 (`designs/c64_kawari`, `software/trx64uk`, the SDK 0.7.5 it builds on), after TRX64U's audit of 2026-10-04
(every register, pin and capability bit Gideon's application drives) and its update of 2026-12-23. `top` is `designs/c64_kawari/top.v`, `us`
`designs/c64_kawari/ultimate_sys.vhd`.

| ID | Feature | What is missing in TRX64UK | Where it shows |
|----|---------|----------------------------|----------------|
| G03 | Some cartridge types, GeoRAM | No Final Cartridge I and III, Super Snapshot 5, KCS Power, Atomic / Nordic Power, Epyx Fastload, Westermann, COMAL 80, EXOS, Pagefox, Kingsoft Business Basic, Blackbox V3/V4/V8/V9, Super Games, Zaxxon, GeoRAM. The supported types are in `tools/cart_descriptors/` | the SDK's `c64_cart.cc` refuses them by name; the REU row offers Disabled / Enabled only |
| G07 | Serial bus routing | No Serial Bus Mode (always all connected), no parallel cable, no burst mode: the register 0x10100409 has no reader | `top`: the IEC lines fixed on; CIA 2 port B's parallel cable reads $FF |
| G08 | User port | No user port pins: no RS-232 or modem interfaces, printer cables, MIDI; the user port power setting writes a register nothing reads | `top` has no CIA 2 PB pins |
| G10 | DVI output | The output is always HDMI, never plain DVI; the DVI setting writes a register nothing reads | `top`: `DVI_OUTPUT(1'b0)` |
| G12 | Drive and tape sound | No motor and head sounds; the mixer has no drive or tape inputs | `drive_unit.vhd` `g_audio` false, `top`: drive audio open |
| G13 | ACIA / modem | No SwiftLink or Turbo232, no modem emulation | `us`: 0x1004A000 not decoded, CAPAB_ACIA clear |
| G15 | Network streams | **Decided** (K1 D20, Alex 2026-11-30: "Kein UDP streaming, raus damit"): no video, audio, debug or IEC streams over UDP | `top`: the Ethernet MAC is the only sender |
| G16 | LED strip driven by the C64 | Writes to $D200-$D2FF do not reach the LEDs; the strip's pins are held low | `top` |
| G18 | Some interrupts to the application | None for monitor hot plug (polled only), UNLOCK, GURU | `us` |
| G19 | Some board pins | No S/PDIF, no `WIFI_BOOT` / `WIFI_DIS`, SRQ of the serial bus neither read nor driven, no `RMII_IRQn`, `RMII_RX_ER`, `BOARD_REVn` (the Ethernet link LED and the IEC RESET input are there) | `top` |
| G21 | IEC processor | No SoftIEC drive, no printer emulation, no UltiCopy, no SoftIEC target of the UCI: the IEC block is an idle stub | `us`; CAPAB_HARDWARE_IEC clear |
| T47 | Joystick extras | No WASD as a joystick, no port swap (a USB pad can be put on port 1 or 2) | `app_input.v` |
| T56 | Drive B | **Decided** (K15 D1, Alex 2026-12-23: "nur 1 Laufwerk"): one drive. Drive A is a 1541, a 1571 or a 1581 (K15) | `us`: one `drive_unit`, CAPAB_DRIVE_1541_2 clear |
| T58 | Tape port | No Datasette, no tapecart: no C2N pins | `top` |

Built, and therefore not in the table: the REU at the application's address with enable and size (G01, G02), safe mode with RESTORE held at
power-on (G04), the time of day (G05, a software clock), DMA to $D000-$DFFF while the C64 runs (G06), HDMI scan lines (G09), analog video on the
A/V port (G11), the sampler at $DF20-$DFFF (G14), the debug register $D7FF (G17), the 1571 and 1581 (K15). The full audit of 2026-10-04, which
TRX64UK took over with the code of TRX64U, is in this file's git history.
