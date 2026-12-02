# K3 — bench keys hash code only, a bench is keyed by what it reads (copy of MultiCore's and TRX64-Ultimate's bench algorithms)

**Status:** 🔨 built 2026-12-02; the preload and the records are proven only by a CI run with `[sims]` (Linux), and none is kept while
`pixlayer`, `kw_eeprom` and `hdmi_timing` are red (K1).
**Repo:** TRX64-Ultimate-Kawari: `ci/` (`lib.sh` files_key, `sims.sh`, `sims.txt`, `sims.deps`, `lint.sh`, new `code_hash.py`,
`codehash-requirements.txt`, `install_codehash.sh`, `test_code_hash.py`, `test_key_failstop.sh`, `simreads.c`, `simreads.py`, `sims.reads`,
`sims.threads`), `tools/check_sims_reads.py`, `.github/workflows/matrix.yml` and `nightly.yml`.
**Number:** K3 (registry: the TODO table in `TODO.md`).
**Sources (read only):** TRX64U-MultiCore `origin/main` 07729bd58 (T215, T174 D5, `ci/sims.threads`); TRX64-Ultimate (GitHub) 7ae6396 and
fef6947 (2026-12-01).

Open (one line, as in the TODO table): first [sims] run proves the preload; nothing kept while K1's benches are red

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
- **Stays as TRX64-Ultimate has it:** the gateware key (`tree_key`, raw index), the Hetzner path (hz_vivado, hz_publish), the builder's
  side. TRX64-Ultimate has no code hash and MultiCore has no Hetzner path: the combination exists nowhere to copy.
- **Not taken from MultiCore:** its plan (`ci/plan.py`), lanes, `owner_of`/experimental cores, red marks, image id, the `ctl| ` verdict
  rule, `ci/key_alias.sh` (no key of a released artifact moves).

## 2. What changed

- `ci/lib.sh` `files_key`: MultiCore's form (`code_hash.py check`, `keep` drops documentation, `hash-paths` hashes the normalised content,
  every stage fails the key with a message). `tree_key` and `gateware_key` unchanged. Used by `ci/sims.sh` and `ci/bootstate.sh` only, both
  in trx64u-sim, which carries the pinned tree-sitter (MultiCore's image).
- `ci/sims.sh`: MultiCore's, minus the parts above, plus TRX64-Ultimate's solo rule and `CI_SIMS_TMO_PCT` (also in `--limit` and
  `--record`). Parallel benches on the core budget, longest first, a bench wider than the budget alone; then the long ones alone. Budget:
  `-j`, else `CI_SIMS_CORES`, else `CI_SIMS_JOBS` capped to half the cpus. `KEY_EPOCH` 2. Every bench runs under the preload; its first PASS
  writes the runner's record (`$CI_SIMS_OK/reads/<bench>`, inside the cached `ci-cache`) and the marker under the recorded key.
- `ci/sims.threads`: `scaler` 3, `text_geom` 3 (`JOBS=3` -> `xargs -P` in their `run.sh`); every other bench 1 (no background job; the
  `JOBS=3` of the Verilator benches reaches only `verilator --build -j`). `ci/sims.reads`: no committed record (records are taken on Linux).
- `matrix.yml` sims job: `CI_SIMS_TMO_PCT: "150"`; `matrix.yml` and `nightly.yml`: `CI_SIMS_CORES=$(nproc)` instead of `CI_SIMS_JOBS` (the
  hosted job has the runner alone; MultiCore's half would take the parallel benches from four to two, and the tier-2 job of run 46944339525
  ran over three hours at four, against `timeout-minutes: 350`).
- `ci/lint.sh` tree: `test_code_hash.py`, `test_key_failstop.sh` (files_key's stages; `tree_key` needs no `code_hash.py`),
  `tools/check_sims_reads.py` and its selftest (MultiCore's, reading the bench names from `ci/sims.txt` instead of its `ci/plan.py`).
- Comments fixed: `ci/sims.deps` (the key holds the bench's name and command, not its timeout; records), `matrix.yml` (the cache is saved
  only when the job succeeded).

## 3. Proofs (2026-12-02, this Mac, tree-sitter from `ci/install_codehash.sh` in the scratchpad)

- `ci/keys.sh` on `main` and on K3: `c64uk-228629fb3644b36d` both, the released D18 bitstream: K3's push starts no Vivado.
- `CODE_HASH=raw CODE_HASH_DOCS=keep files_key` (K3) against `main`'s `files_key`: the same key for all 41 benches' specs; with the
  normalising all 41 move (every bench runs once after K3).
- A comment line added to `cores/icepi/c64_turbo.v`: turbo's key unchanged (`1d2980502a0d57fd`); `&&` -> `||` in the same file moves it.
- `ci/sims.sh --key`, `--limit`, `CI_SIMS_TMO_PCT=1x5` refused; the scheduler in a scratch repository with four fake benches (one wider
  than the budget, one failing, one solo): order and timeouts as above, the second run cached PASS for the three that passed.
- `ci/lint.sh tree` and `bits:c64_kawari`: every check ok, the new ones included.
- Not provable here: the preload (`simreads.c` needs Linux: `O_TMPFILE`, `/proc`). The first `[sims]` run shows "(record taken)" per bench.

## 4. Known limits

- `pixlayer`, `kw_eeprom` and `hdmi_timing` fail (K1 §5, run 46944339525), so every `[sims]` job is red, `actions/cache` saves nothing,
  and every `[sims]` run runs all benches: K3 saves runs only once they pass. Their fixes are K1's. The three timeouts of that run
  (`scaler`, `avout`, `text_geom`) are what K3's 150 % is for.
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
