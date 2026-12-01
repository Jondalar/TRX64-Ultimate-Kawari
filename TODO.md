# TODO

The one list of trx64uk, the TRX64 Kawari core. IDs never change; Alex sets the order and drops items, Claude only changes the status.
Rows are an overview: ID, status, a short title, one line of what is still open, the link to the details. Details, decisions and
history live in the row's spec (`docs/specs/`, section "Status and history", newest first). `tools/check_todo.py` checks the rows.

This repository counts K numbers (K1 ...). TRX64-Ultimate's list (T, U and OPT numbers) stays in that repository and in this one's
first commit (7ccd48d); a row of it comes over only as a K row.

Status: 🔨 in progress · ⏭ next · ⏸ later · ✖ dropped · ✅ done · ❌ won't do · 📅 planned

| ID | Status | Title | Open | Details |
|---|---|---|---|---|
| K1 | 🔨 | trx64uk: the Kawari core (v1.20 + extensions) on the C64U, without monitor and ring | K1.5 board test; K1.6 CI build and board test; D17 R56A; D20 rest: Q10, Q11; open 1x parts with Alex | [K1](docs/specs/K1-kawari-core.md) |
| K2 | 🔨 | Vivado switchable: our builder or a rented Hetzner server (K1 D22, port of TRX64-Ultimate U27) | proof runs on Hetzner (parity, end to end); merge to main; App permission Variables: Read and write | [K2](docs/specs/K2-vivado-hetzner-switch.md) |
