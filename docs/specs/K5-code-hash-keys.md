# K5 — every CI key hashes code only: a comment never starts a build, a bench or a boot (port of TRX64-Ultimate U31)

**Status:** ✅ built 2026-12-05 on `main`: TRX64-Ultimate's U31 (MultiCore's T215 normaliser on every key and on "changed") taken 1:1;
local proofs green (§4); CI run 47537179546 (f3c98d1) green, the new key built once on Hetzner (WNS +0.072 ns, as under the old key),
pre-release `uk-main-f3c98d11`. The builder's key code list fixed 2026-12-16 (§5).
**Repo:** TRX64-Ultimate-Kawari: `ci/code_hash.py`, `ci/test_code_hash.py`, `ci/install_codehash.sh` (TRX64-Ultimate's, replacing K3's
MultiCore copies), `ci/ephemeral/codehash.sh` (new); `ci/lib.sh` (`tree_key`, `files_key`), `ci/lane.sh` (`differs`), `ci/dispatch.py`;
`ci/ephemeral/vivado_build.sh`; `.github/workflows/matrix.yml` (`hz_publish`); `ci/lint.sh`, `ci/test_key_failstop.sh`; comments in
`ci/bitstream.sh`, `ci/bootstate.sh`; `docs/specs/K3-ci-keys-and-benches.md`, `PROVENANCE.md`.
**Number:** K5 (registry: the TODO table in `TODO.md`).
**Source (read only):** TRX64-Ultimate (GitHub) branch `ci-codehash`, code head 0c96563 (commits e4407c6, 219da28, 0c96563; docs e270f34),
PR #23 to `integration`, its CI run 47523772526 green; its spec `docs/specs/U31-code-hash-keys.md` there. U31 is the port of TRX64U-MultiCore
T215.

Open (one line, as in the TODO table): none

## 1. Origin

Alex, 2026-12-05, in TRX64-Ultimate: "Kommentare sollten GAR KEINE Builds, keine Simulationen UND keine Benches starten." The same day,
relayed by the TRX64-Ultimate session: "Kawari does it the same way". So K5 takes U31 1:1 once its CI run was green.

Before K5 the bench and boot-state keys (`files_key`) already hashed code only (K3, MultiCore's copy). The bitstream key (`tree_key` over
`GATEWARE_SPECS`, entry `c64uk-<key>`) still hashed the git blob ids, so a comment in a `.v`, `.vhd` or `.xdc` cost a Vivado run (on
Hetzner, `VIVADO_HOST=hetzner`); `ci/lane.sh` `differs` and `ci/dispatch.py` asked `git diff`, which sees every byte.

## 2. Decisions

U31's D1-D8 hold here as they are written there; what differs is named.

- **D1:** a comment starts nothing (no Vivado run, no bench, no boot); a documentation file neither (`is_doc`: `FROM`, `*.md`, `README*`,
  `PROVENANCE*`, `LICENSE*`/`LICENCE*`, `COPYING*`; with a code extension, such as `README.v`, it stays code).
- **D2:** one normaliser for every key and every "changed": `ci/code_hash.py`, TRX64-Ultimate's (MultiCore's T215 byte for byte plus the
  subcommand `changed`), pins tree-sitter 0.26.1, tree-sitter-language-pack 1.23.1. The three repositories hash alike.
- **D3:** comments are cut by the parse; a comment with a tool directive (`synthesis`, `pragma`, `translate_off/on`, `lint_off`, `verilator`
  ...) stays; a file without a grammar or with a parse that cannot be trusted hashes raw (logged).
- **D4 fail-closed:** no pinned install, no key (`code_hash.py check` first); every stage inside `tree_key`/`files_key` fails the key;
  `changed` fails the lane or the dispatcher, never "unchanged".
- **D5:** `CODE_HASH=raw CODE_HASH_DOCS=keep` gives the keys as they were before K5, bit for bit (§4 h).
- **D6:** `code_hash.py changed BASE HEAD -- <pathspecs>` decides `differs` (core lane step 3) and the dispatcher's count.
- **D7 where the libraries come from:** as in U31 D7, for the jobs this repository has: `trx64u-build@sha256:706a976b…` (dispatch, bits,
  core, the pre-release in `pipeline.yml`): the image's `/opt/codehash`; `trx64u-sim@sha256:3e366a08…` (lint, sims, nightly): its system
  install; the Hetzner server (`hz_vivado`, `ci/ephemeral/vivado_build.sh`): `/opt/codehash` copied out of the trx64u-build image by its
  digest (`ci/ephemeral/codehash.sh`), mounted into vivado-env, checked there before the build, `ci/keys.sh` run in the image; `hz_publish`
  (GitHub-hosted, no image): `ci/install_codehash.sh "$RUNNER_TEMP/codehash"`; the builder (vivado-env, `/cache` mounted): MultiCore's
  `/cache/multicore/pylibs-cp310`, on loan. The `emu` job makes no key. `ci/lint.sh` checks that every trx64u-build digest of the workflows
  equals `codehash.sh`'s.
- **D8 no key migration:** no `ci/key_alias.sh` (as in U31: the bitstream's cache is the immutable release `uk-bit-c64uk-<key>`, which
  `ci/publish_bits.py` checks against this tree's key). The new key costs one Vivado run, once: `c64uk-653ba26b988e3fe8` (the released one,
  v0.2.2's RTL) -> `c64uk-f8938b90918a2be3` for the same RTL. The bench keys were normalised already (K3): of the 42, only `ultsys` (keyed by
  the whole tree, which holds `ci/`) moves with this commit.

## 3. What was taken, and what not

- **Taken byte for byte, plus two header lines that map "U31" to K5:** `ci/code_hash.py`, `ci/test_code_hash.py` (case g on
  `cores/icepi/T65/T65_ALU.vhd`, which this tree has too; case l for `changed`), `ci/install_codehash.sh` (DIR required, `python3 -m pip`),
  `ci/ephemeral/codehash.sh`. `ci/codehash-requirements.txt` was equal already.
- **Taken, in this tree's files:** `ci/lib.sh` `tree_key`/`files_key` and their comments (TRX64-Ultimate's text but `core:trx64uk` and the
  K5 names; the rest of the file was equal); `ci/lane.sh` `differs` and the step-3 comment; `ci/dispatch.py` (import, the count, the
  summary); `ci/ephemeral/vivado_build.sh` (codehash.sh, `ci/keys.sh` in the image, the mount into the build); `matrix.yml` `hz_publish`'s
  install step; `ci/lint.sh` (the digest check); the comments of `ci/bitstream.sh` and `ci/bootstate.sh`. `ci/sims.sh` and `ci/sims.deps`
  said "code" since K3.
- **Not here because this tree has no such file:** `ci/ephemeral/vivado.sh` and `ephemeral-b.yml` (TRX64-Ultimate's Hetzner experiment).
- **Kept from K3, adapted:** `ci/test_key_failstop.sh` (TRX64-Ultimate did not take it): its fake `code_hash.py` now passes `index` and
  prints a message on a failure, as the real one does; tree_key's cases (all fine, `check` fails, `index` fails) replace K3's "tree_key
  needs no code_hash.py", as in MultiCore's test (its gideon `sha256` stage is MultiCore's only).
- **Not taken (as in U31):** `ci/key_alias.sh` (D8), MultiCore's `tree_key` excludes and gideon `find` list, `ci/plan.py`.

## 4. Checks (2026-12-05, this Mac, Python 3.12, the pins from `ci/install_codehash.sh` in the scratchpad)

1. `python3 -I ci/test_code_hash.py`: 0 failed (a-l, g on `T65_ALU.vhd`). `bash ci/test_key_failstop.sh`: 7 ok, 0 failed.
   `ci/lint.sh tree`: green. The digest check fails when `codehash.sh`'s digest differs (negative control).
2. **h, the old keys:** scratch clones, old code = HEAD 9a9e0a0, new code = this commit, both on the new tree: gateware key old
   `c64uk-653ba26b988e3fe8` = new with `CODE_HASH=raw CODE_HASH_DOCS=keep`; normalised `c64uk-f8938b90918a2be3`. The 42 bench keys of the
   old and the new `files_key` are equal (the new form changes no bench key).
3. **Negative controls** (one commit per case on C1, the new code):

   | Case | Edit | Gateware key | Bench keys moved (of 42) | `changed` |
   |---|---|---|---|---|
   | C1 (on C0) | comments only: `designs/c64_kawari/top.v`, `uci_unit.vhd`, `pins.xdc`, a new and an edited comment line each | **same** | **0** | nothing |
   | C2a | `top.v` `CIA_PWR_EN 1'b1` -> `1'b0` | moved | 1 (`ultsys`) | `top.v` |
   | C2b | `uci_unit.vhd` `io_read <= '0'` -> `'1'` | moved | 6 (`dma_bus eth input uci uci_core ultsys`) | `uci_unit.vhd` |
   | C2c | `pins.xdc` first `LVCMOS18` -> `LVCMOS33` | moved | 1 (`ultsys`) | `pins.xdc` |
   | C3a | `T65_ALU.vhd` `-- pragma translate_off` -> `translate_on` | moved | 7 (the T65 readers + `ultsys`) | `T65_ALU.vhd` |
   | C3b | that `translate_off` line removed | moved | 7 | `T65_ALU.vhd` |
   | C4 | documentation only: `cores/icepi/ORIGIN.md`, `vendor/gideon/VENDOR.md`, `cores/icepi/hdmi/LICENSE-MIT`, a new `designs/c64_kawari/README.md` | **same** | **0** | nothing |

   `ci/dispatch.py` with `BASE_SHA`: C0..C1 `changed=0`, C1..C4 `changed=0`, C1..C2a `changed=1`. `ci/lane.sh core:trx64uk changed`:
   "the gateware: no" for C0..C1 and C1..C4, "yes" for C1..C2a.
4. **Coverage:** 8 files of the gateware key hash raw (the cut does not re-parse to the same tokens, or Tcl errors): `tools/vivado_lib.tcl`,
   `designs/c64_kawari/build.tcl`, `hdmi_enc/packet_picker.sv`, `vicii-kawari/hdl/sprites.v`, `hdl/common.vh`, `cores/icepi/vicii_kawari.vh`,
   `c64_redip_sid/sid_multi.sv`, `reDIP-CIA` `cia_control.sv`: a comment there still moves the key (the safe side). As U31 measured: in
   Tcl/XDC a trailing `;# comment` added moves the key (the `;` is a token).
5. **CI:** run 47537179546 (f3c98d1, no `[sims]`): every job green. The dispatcher (trx64u-build, Python 3.10) named the missing entry
   `c64uk-f8938b90918a2be3`, the key of the Mac (Python 3.12, arm64). Lint tree (trx64u-sim): the self-test and the digest check green.
   Hetzner: `codehash.sh` copied `/opt/codehash` of the trx64u-build image and checked it in vivado-env:2024.1; Vivado ran once for the new
   key (16 min, pass 1 `ExtraTimingOpt`): c64_kawari **WNS +0.072 ns**, the WNS of the same RTL under the old key (K4, run 47512074583).
   `hz_publish` installed the pins on the hosted runner and published `uk-bit-c64uk-f8938b90918a2be3`; the bitstream lane fetched it; the
   core lane said "the gateware: no, its TOML A: no, the app: no" (the RTL did not change, only its key's hash: the switch itself); the
   emulator test and the pre-release `uk-main-f3c98d11` green.

## 5. Open

- None. The builder's key code (MultiCore's `trx64mc-builder`, row `kawari`) is fixed in its `main`: b2d5ae6 puts `ci/code_hash.py` and
  `ci/codehash-requirements.txt` into `pull/keycode-uk.txt` beside `ci/keys.sh` and `ci/lib.sh` (read there 2026-12-16), and da3e0cc
  mounts the pinned libraries read-only into its scratch job (outside commits). Since K12 a fork's pull request no longer goes to the
  builder; a `VIVADO_HOST=builder` push keys and builds with both fixes.

## 6. Status and history

- 2026-12-05: TRX64-Ultimate's session: U31 green (run 47523772526, 0c96563), with its list of what it took from MultiCore and what not.
  Taken 1:1 here (§3), proven locally (§4).
- 2026-12-05: pushed f3c98d1; run 47537179546 green (§4.5): the new key `c64uk-f8938b90918a2be3` built once on Hetzner, WNS +0.072 ns.
  MultiCore told about `keycode-uk.txt` (§5).
- 2026-12-16: the builder's two gaps, found by TRX64-Ultimate on its PR #45 (key run: "can't open file .../ci/code_hash.py"; build:
  no pinned libraries in the scratch job), fixed in `trx64mc-builder` `main` b2d5ae6 and da3e0cc, both rows (fw, kawari); done (§5).
