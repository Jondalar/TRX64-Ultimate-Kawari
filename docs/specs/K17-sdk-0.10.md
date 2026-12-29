# K17 — trx64uk on SDK 0.10.0

**Status:** 🔨 built 2026-12-29; not on a board yet.
**Repo:** TRX64-Ultimate-Kawari (`software/trx64uk/sdk.pin`, `base/menu.toml`, `tools/emu_ops.py`, `tools/fatread.py`, `tools/fatwrite.py`; comments).
**Number:** K17 (registry: the TODO table in `TODO.md`). **Source:** `trx64-mc/sdk-foundation`, release `sdk-0.10.0` (commit 256ea4a6, base API 4.6).

Open (one line, as in the TODO table): board test (S1-S3)

## 1. Origin

Alex, 2026-12-29: move to SDK 0.10.0 and push to `main` after green checks, *"Ja bitte, inkl. 100T target"*. Before it was SDK 0.7.5 (K15).

## 2. What changes for the person at the board

- **The core's web page:** `http://<board>/` shows the running core's menu, drives and settings. It asks for the board's four digit PIN.
- **One access key** for the host and all cores, made in the host (F8, tab Network). The core makes none and asks no question of its own any more.
- **F1 begins with `Reset` and `Restart Core`**, both the base's. Our rows "Reset" and "Reload ROMs, reset" are gone from `menu.toml`. `Reset` runs
  `machine.cold_reset`, as ours did. The operation `machine.reload_roms` stays for REST.
- **Under a host older than 0.4.0:** the page and the routes that need the key stay closed unless that host has granted a token already. `Restart Core`
  loads the ROMs again and resets as `[restart]` says (64 KiB cleared, Kawari and drive A start again: K1 D26). Under host 0.4.0 the host starts the
  whole core again, bitstream and application.

## 3. Both FPGA parts

The gateware is unchanged, so both bitstreams of K16 are used as they are. The SDK's packer still knows the XC7A50T only: the XC7A100T's file is packed
through `tools/cor_part.py` as before.

## 4. The emulator test

`POST /v1/ui/grant` is gone from the base. `emu_ops.py` writes a made-up key as `/Flash/trx/ui.token` into the emulated flash before the start
(`fatwrite.py` and `fatread.py` from sdk-foundation) and sends it with every request.

## 5. Board tests

- S1: F1 shows `Reset` and `Restart Core` first; both work, Kawari's settings stay.
- S2: host 0.4.0: the web page opens with the PIN; a REST call with the key works.
- S3: under the released host the core starts and plays as before.

## 6. Status and history

- **2026-12-29:** `main` run 52527549415 (145ab75) green, pre-release `uk-main-145ab757` with both `.cor` files. Release v0.4.0 (02b86f9, tag run 52535782091 green) is published.
- **2026-12-29:** built. Both `.cor` files pack and pass the SDK's check: 3,821,734 bytes (XC7A50T), 5,129,116 bytes (XC7A100T). ue2emu runs the
  XC7A50T's file: READY., the operations and states equal `base/ops_trx64u.txt` (399 lines), the ROM row, JiffyDOS and 1571 checks pass.
