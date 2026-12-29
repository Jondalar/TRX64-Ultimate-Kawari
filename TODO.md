# TODO

The one list of trx64uk, the TRX64 Kawari core. IDs never change; Alex sets the order and drops items, Claude only changes the status.
Rows are an overview: ID, status, a short title, one line of what is still open, the link to the details. Details, decisions and
history live in the row's spec (`docs/specs/`, section "Status and history", newest first). `tools/check_todo.py` checks the rows.

This repository counts K numbers (K1 ...). TRX64-Ultimate's list (T, U and OPT numbers) stays in that repository and in this one's
first commit (7ccd48d); a row of it comes over only as a K row.

Status: 🔨 in progress · ⏭ next · ⏸ later · ✖ dropped · ✅ done · ❌ won't do · 📅 planned

| ID | Status | Title | Open | Details |
|---|---|---|---|---|
| K1 | 🔨 | trx64uk: the Kawari core (v1.20 + extensions) on the C64U, without monitor and ring | red pixlayer, hdmi_timing; board tests 1581, D26, issue 1; Q10, Q11; 1x parts | [K1](docs/specs/K1-kawari-core.md) |
| K2 | 🔨 | Vivado switchable: our builder or a rented Hetzner server (K1 D22, port of TRX64-Ultimate U27) | none | [K2](docs/specs/K2-vivado-hetzner-switch.md) |
| K3 | ✅ | Bench keys hash code only, benches keyed by what they read (1:1 copy: MultiCore T215, T174 D5, sims.threads; TRX64-Ultimate's timeouts) | none | [K3](docs/specs/K3-ci-keys-and-benches.md) |
| K4 | 🔨 | POT lines: paddles, a 1351, the USB mouse as a 1351 (port of TRX64-Ultimate U29) | board: USB mouse as 1351 (Alex), real 1351 / paddles (MultiCore's tester) | [K4](docs/specs/K4-pot-lines-1351.md) |
| K5 | ✅ | Every CI key hashes code only: a comment starts no build, bench or boot (port of TRX64-Ultimate U31) | none | [K5](docs/specs/K5-code-hash-keys.md) |
| K6 | 🔨 | The board's buttons UI_BUTTON[2:0]: left and middle open the menu, right resets (port of MultiCore T195) | board: a button on the header (needs a cable) | [K6](docs/specs/K6-board-buttons.md) |
| K7 | ✅ | The benches beside Vivado, spread over runners (port of TRX64-Ultimate U34) | none | [K7](docs/specs/K7-sims-split.md) |
| K8 | ✅ | Kawari on upstream's main after v1.20 (b1ee5d7): our patches rebased one by one, enhanced sprites | none | [K8](docs/specs/K8-kawari-upstream-sync.md) |
| K9 | ✅ | SemVer in every trx64uk.cor: x.y.z on its tag, x.y.z-dev+<sha8> else (MultiCore T221's form) | none | [K9](docs/specs/K9-cor-semver.md) |
| K10 | 🔨 | A trx64uk release goes into the core registry (trx64-mc/registry publish-entry.yml, MultiCore T239.4.5) | the first run started by a published release (v0.3.2) | [K10](docs/specs/K10-registry-entry.md) |
| K11 | 🔨 | JiffyDOS: the switch "ROM set" (Standard / JiffyDOS) with the person's own KERNAL and drive ROMs (MultiCore T185's form) | board test with Alex's kit (S5, S6) | [K11](docs/specs/K11-jiffydos.md) |
| K12 | 🔨 | A fork's pull request builds no gateware: the maintainer pushes its commit to a branch here, whose run builds it (port of TRX64-Ultimate U43) | first fork PR (S4) | [K12](docs/specs/K12-fork-prs-one-path.md) |
| K13 | 🔨 | Turbo: one write to $DF01 starts one REU transfer, not two (port of TRX64-Ultimate PR #45, issue #43) | board test (S3) | [K13](docs/specs/K13-reu-one-start-turbo.md) |
| K14 | 🔨 | ROM rows: the core's own roms folder, file rows with the file selector; F3 stores the path (port of TRX64-Ultimate U45, #48, #49) | board test (S4) | [K14](docs/specs/K14-rom-rows-own-folder.md) |
| K15 | 🔨 | Drive A as a 1541, a 1571 or a 1581: MultiCore's cbm_drive, the drive model (SDK 0.7.5), .d71/.g71, the GEOS 1571 RAM drive (T332's form, one drive) | board test (S1-S3) | [K15](docs/specs/K15-drive-1571.md) |
| K16 | 🔨 | Both FPGA parts, XC7A50T and XC7A100T, in every run and release; Vivado on Hetzner by default | 100T: board test; registry pin for two files (§4) | [K16](docs/specs/K16-both-parts.md) |
| K17 | 🔨 | trx64uk on SDK 0.10.0: the core's web page with the board's PIN, one access key, Reset and Restart Core from the base | board test (S1-S3); release (Alex) | [K17](docs/specs/K17-sdk-0.10.md) |
