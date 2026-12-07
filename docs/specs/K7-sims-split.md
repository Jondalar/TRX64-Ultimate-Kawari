# K7 — The benches beside Vivado, spread over runners (port of TRX64-Ultimate U34)

**Status:** ✅ done 2026-12-07 on `main` (d91be34): push run 47934471276 green (benches skipped, the bitstream job without waiting); run
47935929252 (dispatched, `extra=sims`, tier 2) green on 10 runners in 11.5 minutes.
**Repo:** TRX64-Ultimate-Kawari: `.github/workflows/matrix.yml` (jobs `dispatch`, `sims`, `bits`), `ci/dispatch.py`, `ci/sims.sh`
(`--shards`); comments in `ci/select.sh`, `.github/workflows/pipeline.yml`, `docs/specs/U20-github-home.md`.
**Number:** K7 (registry: the TODO table in `TODO.md`).
**Source (read only):** TRX64-Ultimate PR #26 (merge 50284a3 on `integration`, parent bc2f43c), its spec `docs/specs/U34-sims-split.md`.

Open (one line, as in the TODO table): none

## 1. Origin

Alex, 2026-12-07, after TRX64-Ultimate's U34: "schau dir unbedingt die pipeline actions von FW nochmal an, ... da laufen nun dinge
parallel"; asked whether Kawari takes U34 as K7 once TRX64-Ultimate's first split run is green: "Yes please !".

What the code did here, as there before U34:

- `bits` needed `sims` (`matrix.yml`: `needs: [dispatch, approve, sims, hz_publish]` and a condition on `needs.sims.result`): the bitstream
  report, the core build and the emulator test waited for every bench. Vivado on Hetzner (`hz_start`, `hz_vivado`) did not wait.
- One hosted runner ran all benches of the tier. Run 47684539183 (K6, `[sims]`): 25 of 43 benches ran, about 3 hours; `scaler` alone
  3833 s, `turbo` 2143 s, `slot` 1799 s.

## 2. Design (U34's, taken)

- `bits` no longer needs `sims`. The Result (the matrix) still needs every job, so a red bench keeps the run red and `pipeline.yml`'s
  Pre-release (which needs the matrix green) does not happen. A bench listed in `ci/sims.red` stays known red as before (K3).
- `ci/sims.sh -t TIER --shards N` prints the runners: each long bench (timeout >= `SOLO_TIMEOUT`, 2400 s) on a runner of its own, named
  after it; the others in N groups, the longest timeout first into the group with the least sum of timeouts. `ci/dispatch.py` turns it into
  the output `sims_shards` (N = `SIMS_GROUPS` = 3); the `sims` job is a matrix over it and runs `ci/sims.sh -t TIER <benches>` on each runner
  (its core budget as before: the runner's `nproc`).
- Tier 2 here: 7 runners of one bench (`scaler`, `slot`, `turbo`, `ddr2_traffic`, `pixlayer`, `still60`, `text_geom`) and 3 groups of 12.
  The longest single bench is `scaler` (64 min in run 47684539183).
- The PASS markers and the runner's records stay in GitHub's cache, one entry per runner (`ci-cache-sims-<bits>-<shard>-<sha>`). A runner
  without its own entry restores the lane's newest (`ci-cache-sims-<bits>-`); the first run after this change restores the old
  single-runner entry, which holds every marker. A marker is keyed by the bench's code, so a foreign entry never passes a bench, it only
  costs a rerun; when `ci/sims.txt` changes and a bench lands in another group, it runs once more.
- Unchanged: the tier rules (`ci/select.sh`), `ci/sims.txt` and its timeouts, the verdicts (`KEY_EPOCH` stays 2), `nightly.yml` (not run,
  Alex), Vivado on Hetzner.

## 3. Taken, adapted

- `ci/dispatch.py`, `ci/select.sh`, `pipeline.yml`: U34's hunks (FW's diff bc2f43c..50284a3 applied with `patch`); "U34" reads "K7" here,
  `SIMS_GROUPS` names this repository's longest bench.
- `matrix.yml`: U34's changes by hand (this file has K2's Hetzner jobs and K3's records): `sims_shards` output, the `sims` job's name,
  `include` matrix, `BENCHES`, per-runner cache key with the lane's prefix as the second restore key, the bash step; `bits` without `sims`.
- `ci/sims.sh`: this repository's is K3's (MultiCore's, with records and the core budget), not TRX64-Ultimate's, so U34's `--shards` block
  goes in after `SOLO_TIMEOUT` (the same value, 2400); it reads only `ci/sims.txt`.

## 4. Checks (2026-12-07, this Mac)

| Check | Result |
|---|---|
| `ci/sims.sh -t 2 --shards 3` | 7 single runners and group1-3 (12 benches each) |
| `ci/sims.sh -t 1 --shards 3` | `scaler`, `text_geom` alone, 3 groups of 9 |
| `ci/sims.sh --shards x` | exit 2, "--shards x is no count" |
| `ci/dispatch.py --tier 2` / `--tier 0` | `sims_shards` with 10 entries / `sims_shards=[]` |
| `tools/check_workflows.py` | workflows: ok |
| `ci/lint.sh` (with `CODE_HASH_LIBS` set, as CI's image has it) | all ok |

## 5. Open

- Nothing.

## 6. Status and history

- 2026-12-07: TRX64-Ultimate's U34 merged (PR #26). Alex: Kawari takes it as K7 once U34's first split run is green. Built and checked
  locally (§4). TRX64-Ultimate's run 47926598823 (`integration`, tier 2) green: 12 sims runners from 21:47, the bitstream, core and
  emulator test done by 21:53 without waiting, the last bench (`turbo`) at 22:27, the Result at 22:27: 41 minutes in all.
- 2026-12-07: pushed (d91be34). Push run 47934471276 green: no `[sims]`, the sims matrix skipped, the bitstream job right after the
  dispatcher, pre-release `uk-main-d91be34e`. To see the split run once, run 47935929252 dispatched on `main` with `extra=sims` (tier 2):
  green, 10 sims runners from 22:37; every bench a cached PASS from the old single-runner entry but the known red (`pixlayer` on its own
  runner, 10.5 min; `hdmi_timing` in group1, 8 min; `kw_eeprom`), reported KNOWN RED; the bitstream, core and emulator test done by
  22:43 without waiting; the Result at 22:48, 11.5 minutes in all.
