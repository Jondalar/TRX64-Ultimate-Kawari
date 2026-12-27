# 0072. The core is built for both FPGA parts

Date: 2026-12-27

Status: Accepted (supersedes [ADR-0015](0015-no-100t-no-public-release.md))

## Context

[ADR-0015](0015-no-100t-no-public-release.md) dropped the XC7A100T because no such machine was at hand. Machines with that FPGA are now with
users, and MultiCore's core repositories build both parts.

## Decision

Alex, 2026-12-27, passed on by the MultiCore session: *"Umstellen auf Hetzner, 100T vorbereiten bitte"*. One commit gives two bitstreams and one
release gives two files, `trx64uk.cor` (XC7A50T) and `trx64uk_100T.cor` (XC7A100T).

## Consequences

- Every change of the gateware runs Vivado twice.
- A release holds both files or is not made.
- Green timing is no proof for the XC7A100T until a board has run it.

## Links

[K16](../specs/K16-both-parts.md); [T53](../specs/T53-ue2-build.md)
