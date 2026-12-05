# K3 — bench keys hash code only, a bench is keyed by what it reads (copy of MultiCore's and TRX64-Ultimate's bench algorithms)

**Status:** ✅ done 2026-12-03: run 47100057505 (68614b0, `[sims]`) green, 39 of 42 benches PASS, the three known red of `ci/sims.red`
reported, not fatal; the job's cache was saved (§3). Built 2026-12-02; the runs before were red (§5).
**Repo:** TRX64-Ultimate-Kawari: `ci/` (`lib.sh` files_key, `sims.sh`, `sims.txt`, `sims.deps`, `lint.sh`, new `code_hash.py`,
`codehash-requirements.txt`, `install_codehash.sh`, `test_code_hash.py`, `test_key_failstop.sh`, `simreads.c`, `simreads.py`, `sims.reads`,
`sims.threads`, `sims.red`), `tools/check_sims_reads.py`, `.github/workflows/matrix.yml` and `nightly.yml`.
**Number:** K3 (registry: the TODO table in `TODO.md`).
**Sources (read only):** TRX64U-MultiCore `origin/main` 07729bd58 (T215, T174 D5, `ci/sims.threads`); TRX64-Ultimate (GitHub) 7ae6396 and
fef6947 (2026-12-01).

Open (one line, as in the TODO table): none

## 1. Origin and scope

Alex, 2026-12-02: *"von FW und MC bitte mal die neuen Bench algos holen, weil das sind immer zu viel sonst"*, then, on a first spec that
also moved the gateware key and asked ten design questions for the Hetzner path and MultiCore's builder: *"Du solltest das pipeline setup
1:1 KOPIEREN"*. So K3 copies, and designs nothing:

- **From MultiCore:** `ci/code_hash.py` (T215: comments and documentation never enter a key) for the **bench keys** (`files_key`), the
  records of what a bench reads (T174 D5: `ci/simreads.c` LD_PRELOAD, `ci/simreads.py`, `ci/sims.sh --record/--key/--limit`, the runner's
  records), the core budget of `ci/sims.threads`. Files copied byte for byte: `code_hash.py`, `codehash-requirements.txt`,
  `install_codehash.sh`, `test_code_hash.py`, `simreads.c`, `simreads.py`.
- **From TRX64-Ultimate:** 7ae6396 (`CI_SIMS_TMO_PCT`, 150 in the matrix's sims job) and fef6947 (`text_geom` 2400 s, so it runs alone);
  its solo rule (a listed timeout of 2400 s or more runs after the others, alone; Alex 2026-11-01).
- **Stays as TRX64-Ultimate has it:** the gateware key (`tree_key`, raw index; since K5, 2026-12-05, normalised too, as TRX64-Ultimate's
  U31 does it), the Hetzner path (hz_vivado, hz_publish), the builder's
  side. TRX64-Ultimate has no code hash and MultiCore has no Hetzner path: the combination exists nowhere to copy.
- **Alex's, not a copy (2026-12-03):** *"Nimm die benches aus der Pflicht Pfad"*, for the known red ones only (his choice of two):
  `ci/sims.red`. TRX64-Ultimate and MultiCore both stop the bitstream lane on a red sims job; MultiCore's nearest rule, its
  experimental cores, is per core, and this repository has one.
- **Not taken from MultiCore:** its plan (`ci/plan.py`), lanes, `owner_of`/experimental cores, red marks, image id, the `ctl| ` verdict
  rule, `ci/key_alias.sh` (no key of a released artifact moves).

## 2. What changed

- `ci/lib.sh` `files_key`: MultiCore's form (`code_hash.py check`, `keep` drops documentation, `hash-paths` hashes the normalised content,
  every stage fails the key with a message). `tree_key` and `gateware_key` unchanged (until K5). Used by `ci/sims.sh` and `ci/bootstate.sh` only, both
  in trx64u-sim, which carries the pinned tree-sitter (MultiCore's image).
- `ci/sims.sh`: MultiCore's, minus the parts above, plus TRX64-Ultimate's solo rule and `CI_SIMS_TMO_PCT` (also in `--limit` and
  `--record`). Parallel benches on the core budget, longest first, a bench wider than the budget alone; then the long ones alone. Budget:
  `-j`, else `CI_SIMS_CORES`, else `CI_SIMS_JOBS` capped to half the cpus. `KEY_EPOCH` 2. Every bench runs under the preload; its first PASS
  writes the runner's record (`$CI_SIMS_OK/reads/<bench>`, inside the cached `ci-cache`) and the marker under the recorded key.
- `ci/sims.threads`: `scaler` 4 (`JOBS=4`, 2026-12-03, §5), `text_geom` 3 (`JOBS` -> `xargs -P` in their `run.sh`); every other
  bench 1 (no background job; the `JOBS=3` of the Verilator benches reaches only `verilator --build -j`). `ci/sims.reads`: no committed
  record (records are taken on Linux).
- `matrix.yml` sims job: `CI_SIMS_TMO_PCT: "150"`; `matrix.yml` and `nightly.yml`: `CI_SIMS_CORES=$(nproc)` instead of `CI_SIMS_JOBS` (the
  hosted job has the runner alone; MultiCore's half would take the parallel benches from four to two, and the tier-2 job of run 46944339525
  ran over three hours at four, against `timeout-minutes: 350`).
- `ci/lint.sh` tree: `test_code_hash.py`, `test_key_failstop.sh` (files_key's stages; since K5 tree_key's too),
  `tools/check_sims_reads.py` and its selftest (MultiCore's, reading the bench names from `ci/sims.txt` instead of its `ci/plan.py`).
- `ci/sims.red` (2026-12-03): the known red benches, `<bench>|<reason>`. `ci/sims.sh` runs them as before; a listed bench that fails
  is reported under `KNOWN RED` and does not fail the stage (a bench without a result still does), a listed bench that passes is
  reported to be taken off. So a `[sims]` job with only known red benches is green: the lane goes on and `actions/cache` keeps the
  markers and records. `ci/lint.sh` bits:c64_kawari: every name is a bench of `ci/sims.txt`, once, with a reason. Not in any key
  (`ci/keys.sh` still `c64uk-228629fb3644b36d`), `KEY_EPOCH` unchanged (no bench's verdict changes, only the stage's).
- Comments fixed: `ci/sims.txt`'s header (no push runs a bench unless it asks, ci/select.sh sims-demand; it said tier 1 on every push),
  `ci/sims.deps` (the key holds the bench's name and command, not its timeout; records), `matrix.yml` (the cache is saved
  only when the job succeeded).

## 3. Proofs (2026-12-02, this Mac, tree-sitter from `ci/install_codehash.sh` in the scratchpad)

- `ci/keys.sh` on `main` and on K3: `c64uk-228629fb3644b36d` both, the released D18 bitstream: K3's push starts no Vivado.
- `CODE_HASH=raw CODE_HASH_DOCS=keep files_key` (K3) against `main`'s `files_key`: the same key for all 41 benches' specs; with the
  normalising all 41 move (every bench runs once after K3).
- A comment line added to `cores/icepi/c64_turbo.v`: turbo's key unchanged (`1d2980502a0d57fd`); `&&` -> `||` in the same file moves it.
- `ci/sims.sh --key`, `--limit`, `CI_SIMS_TMO_PCT=1x5` refused; the scheduler in a scratch repository with four fake benches (one wider
  than the budget, one failing, one solo): order and timeouts as above, the second run cached PASS for the three that passed.
- `ci/lint.sh tree` and `bits:c64_kawari`: every check ok, the new ones included.
- Not provable here: the preload (`simreads.c` needs Linux: `O_TMPFILE`, `/proc`). Run 46978737833 shows it: 37 benches
  "PASS (record taken)"; four budget slots in parallel, seven alone; `scaler` 5010 s and `text_geom` 1337 s alone pass at 150 %.
- `ci/sims.red` (2026-12-03, the builder's bash 5.2, a scratch repository, fake code hash): `ok`, `redfail` (listed, fails), `redpass`
  (listed, passes) -> rc 0, `redfail` under KNOWN RED, `redpass` "take it off"; plus `newfail` (not listed) -> rc 1, `FAILED: newfail`.
  `ci/lint.sh bits:c64_kawari` refuses a name that is no bench and a line without a reason. The Mac's bash 3.2 cannot run `ci/sims.sh`
  (an empty array under `set -u`).
- Run 47052454640 (c4b94d8, dispatch `extra=sims`, sims job 5 h 0 min): `ci/sims.red` in CI: `avout` (TIMEOUT 2250 s), `kw_eeprom`,
  `hdmi_timing`, `pixlayer` under "KNOWN RED (ci/sims.red, reported, not fatal)"; 36 PASS "(record taken)"; `FAILED: scaler` (TIMEOUT
  after 5400 s alone, 5010 s in run 46978737833 with the same inputs).
- Run 47100057505 (68614b0, push `[sims]`, sims job 3 h 58 min, benches 237 min): 42 of 42 run, 39 PASS "(record taken)" (`scaler`
  4076 s alone with `JOBS=4`, `pot` 129 s, `avout` 2031 s), KNOWN RED `kw_eeprom`, `hdmi_timing`, `pixlayer`; `avout` noted "listed in
  ci/sims.red, passed: take it off"; job green, "Cache saved with key: ci-cache-sims-c64_kawari-68614b02…"; pre-release
  `uk-main-68614b02`.

## 4. Known limits

- `pixlayer`, `kw_eeprom` and `hdmi_timing` are red (K1 §5) and run at every `[sims]` run though known red (no PASS marker; 26 min of
  bench time in run 47100057505: `pixlayer` 924 s, `hdmi_timing` 613 s, `kw_eeprom` 0 s): their fixes are K1's, each takes its line out
  of `ci/sims.red`.
- A record only grows (MultiCore's limit). A bench file whose parse has errors is hashed raw, so a comment there still moves that bench's
  key (seen: `vicii-kawari/hdl/sprites.v`, `vicii_kawari.vh`, `c64_redip_sid/sid_multi.sv`).
- `BUILD.md:17-20` still describes the Gitea stages (found here, not K3's file).

## 5. Status and history

- 2026-12-02: Alex: "von FW und MC bitte mal die neuen Bench algos holen" and "Ja bitte" to one item K3. A first spec (f533210) also moved
  the gateware key through the code hash and asked Q1-Q10 for the Hetzner path, MultiCore's builder and the bench runner; Alex answered
  Q1 (a), Q2 "Kawari baut auf hetzner aktuell. Also kein Handlungsbedarf", Q3 (a), then: "Du solltest das pipeline setup 1:1 KOPIEREN".
  Checked: TRX64-Ultimate's `main` (GitHub, fde82e2) has no code hash, MultiCore's `main` no Hetzner path. Q1-Q10 dropped with that
  design; Q6 (the core budget on GitHub's runner) answered by the copy (TRX64-Ultimate's four at a time).
- 2026-12-02: built (§2), proven locally (§3). Not yet run in CI.
- 2026-12-03: run 46978737833 (9513d1e, `[sims]`, sims job 4 h 32 min): 37 PASS "(record taken)", red `pixlayer`, `kw_eeprom`,
  `hdmi_timing`, `avout` (TIMEOUT 2250 s); the job red, so pack, pre-release and the cache were skipped. Alex: "Also was Tun? Nimm die
  benches aus der Pflicht Pfad", then chose "Nur die 6 roten" (of two options; the other: all benches); at the run's end four were
  red (`scaler`, `text_geom` passed), and those four went into `ci/sims.red` (§2, §3). Pushed without `[sims]`: the next `[sims]` run
  proves the green stage.
- 2026-12-03: Alex: "lass mal mit benches laufen bitte im gh runner, damit das mal einmal durch ist". Run 47052454640 (c4b94d8,
  dispatch `extra=sims`): the four of `ci/sims.red` reported, not fatal, as built; `scaler` (unchanged inputs) TIMEOUT after 5400 s alone
  (5010 s the run before: 7 % room), so the job was red and the cache kept nothing again (§3). Alex chose `JOBS=4` and 4800 s for `scaler`
  (of four: `JOBS=4` and 4800 s, 4800 s only, `JOBS=4` only, `ci/sims.red`): it runs alone, so the fourth cpu was idle; limit 7200 s at
  150 %. `ci/sims.sh`'s comment on the runner's speed named TRX64-Ultimate's `scaler` times as if they were this tree's: fixed. Run
  46978737833 had 37 PASS, not 38 as written here and in K1 §5 (41 benches, four red): corrected. Pushed with `[sims]`.
- 2026-12-03: run 47100057505 (68614b0, `[sims]`) green (§3): `scaler` 4076 s with `JOBS=4`, the cache saved; K3 done. `avout` passed
  (2031 s of 2250 s, same code as its two timeouts); Alex chose "Raus + Timeout 2000" (of three: that, out only, keep it listed): out
  of `ci/sims.red`, 2000 s in `ci/sims.txt` (3000 s at 150 %; below `SOLO_TIMEOUT`, so still in the parallel lane). The key of a bench
  is its name and command, not its timeout (`ci/sims.sh` `bench_key`), so `avout`'s PASS marker stays valid.
- 2026-12-05: K5 (TRX64-Ultimate's U31) puts the gateware key and the "changed" decisions on the same code hash; the statements above
  about `tree_key` are marked with it.
