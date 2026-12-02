# K3 — CI keys hash code only, a bench is keyed by what it reads (port of MultiCore T215, T174 D5, sims.threads, TRX64-Ultimate's bench timeouts)

**Status:** 📅 spec only (2026-12-02), nothing built. Waits for Alex's answers (§10) and, for the gateware key, for MultiCore's builder
(Q2). Then built in one go (§9).
**Repo:** TRX64-Ultimate-Kawari: `ci/` (`lib.sh`, `keys.sh`, `sims.sh`, `sims.txt`, `sims.deps`, `order.py`, `lane.sh`, new `code_hash.py`,
`simreads.c`, `simreads.py`, `sims.threads`, `key_alias.py`), `ci/ephemeral/vivado_build.sh`, `.github/workflows/matrix.yml` and `nightly.yml`,
`tools/check_sims_reads.py`. Outside this repository: MultiCore's builder `trx64mc-builder` (the key code list of our row, Q2) and one release
copied in `trx64mc-builds` (Q1).
**Number:** K3 (registry: the TODO table in `TODO.md`).
**Sources (read only):** TRX64U-MultiCore `origin/main` 07729bd58 (T215 `docs/specs/T215-ci-hash-code-only.md`, T174
`docs/specs/done/T174-ci-efficiency.md` D5, and their code; MultiCore line numbers below are of that commit); TRX64-Ultimate 7ae6396 and
fef6947 (2026-12-01).

Open (one line, as in the TODO table): Alex: Q1-Q10 (§10); MultiCore: ci/code_hash.py in the builder's key code (Q2); then one build

## 1. Origin

Alex, 2026-12-02: *"von FW und MC bitte mal die neuen Bench algos holen, weil das sind immer zu viel sonst"* (take the new bench algorithms of
TRX64-Ultimate and MultiCore: too many benches run otherwise), and *"Ja bitte"* to the scope: one item K3, spec first, then one build, of

1. MultiCore T215 `code_hash`: one normaliser behind every "did the code change" decision; comments (tree-sitter) and documentation never
   enter a key (*"It simply cannot be that a comment triggers everything"*). Here: the bench keys and the gateware key.
2. MultiCore T174 D5 `@reads`: `ci/simreads.c` (LD_PRELOAD), `ci/simreads.py`, records of the files each bench really reads,
   `ci/sims.sh --record/--key/--limit`, records extended on the runner.
3. MultiCore `ci/sims.threads`: a core budget, each bench costs the threads it runs.
4. TRX64-Ultimate 7ae6396 (*"GitHub's sims runner gets 1.5 times the bench timeouts"*) and fef6947 (*"text_geom runs alone (2400 s)"*).

Not taken (Alex): MultiCore's lanes (`ci/sims.lane`, `ci/plan.py`'s lane logic, `ci/orchestrate.py`): MultiCore has many cores, we have one.

## 2. The keys we compute today

| Key | Computed by (code) | Runs in | Made of | Decides |
|---|---|---|---|---|
| gateware `c64uk-<K>` | `gateware_key` (`ci/lib.sh:112-114`) -> `tree_key` (`:50-55`): SHA-256 over `git ls-files -s -- GATEWARE_SPECS` (the index blob ids: raw bytes) and `KEY_EXTRA` (part, `vivado-env:2024.1`, `TRX_SID`, `T16_SLOT`, `TRX_FEATURES` of `ci/vivado.env`, `ci/keys.sh:33-48`); printed by `ci/keys.sh:50-54` | job dispatch (`ci/order.py:61`, `matrix.yml:107,112`), lint tree (`ci/lint.sh:44-50`), bits (`ci/lane.sh:34-37` via `ci/fetch_bits.py:57-70`), core (`ci/lane.sh:94,103`), hz_vivado (`ci/ephemeral/vivado_build.sh:62` on the server's host, `ci/bitstream.sh:35` inside vivado-env), hz_publish (`ci/publish_bits.py:55-62,225-227`), the builder (its own copy of the key code of our trusted ref, and `ci/bitstream.sh:35` in vivado-env) | 433 tracked files: `designs constraints cores vendor/gideon tools/vivado_lib.tcl tools/vendor_gideon.sh tools/patches/gideon` without `designs/*/sim/**`, `designs/*/build/**`, `vendor/gideon/VENDOR.md`, `vendor/gideon/software/io/audio/**` (`ci/lib.sh:109-111`) | Vivado: `ci/order.py:117` (no release `uk-bit-<entry>` = missing: the builder's work order, or the hz_* jobs on Hetzner); `ci/bitstream.sh:37-40` (its cache directory) |
| bench key | `bench_key` (`ci/sims.sh:117-126`): SHA-256 over `files_key` (`ci/lib.sh:65-89`: `git hash-object` of the working-tree files of the bench's `ci/sims.deps` specs, else of `designs cores vendor tools ci`, `ci/sims.sh:112,123`), the bench's name and command (not its timeout), `trx64-sim-env:4 epoch 1 <tool_versions>` (`:74`) | job sims (`matrix.yml:403-446`, trx64u-sim), `nightly.yml` | 40 benches with a `ci/sims.deps` line; `ultsys` has none (the whole tree) | the marker `$CI_SIMS_OK/bench/<name>.<key>` = cached PASS (`ci/sims.sh:167`) |
| boot state | `ci/bootstate.sh:56-59` (`files_key` of its `-k` specs, the model binary's SHA-256) | the bench `ultsys` (`designs/c64_kawari/sim/ultsys/run.sh:14`) | `cores`, `ci/roms.txt`, `designs/c64_kawari/mem`, `tools/rom2mem.py` | `/cache/boot-state`: in a GitHub container an empty directory every job, so never a hit there |
| GitHub cache keys | `matrix.yml:442` `ci-cache-sims-<bits>-<sha>`, `:497` `bit-<entry>`, `:397,:552` `sdk-release-<hashFiles(sdk.pin)>`, `:617` `gideon-roms-<commit>` | GitHub | a commit, an entry name, one pin file's bytes | a restore; a miss costs seconds |

There is no `.cor` or app key. The core lane builds the app and packs `trx64uk.cor` on every push (`ci/lane.sh:89-98`, no cache check). Its
step `changed` (`ci/lane.sh:77-87`) only prints `git diff --quiet` answers into `$HANDOFF/core-trx64uk/changed`, which nothing reads. So the
"app key" part of item 1 has nothing to normalise; the printed gateware answer is made to agree with the key (§9 step 11).

## 3. The mechanisms

### 3.1 T215 `code_hash`

**MultiCore.** `ci/code_hash.py`: `normalise` (148-197) parses a file with tree-sitter 0.26.1 and tree-sitter-language-pack 1.23.1 (exact pins,
`ci/codehash-requirements.txt`; they decide the hash). Grammar by extension (34-40): verilog (`.v .sv .vh .svh`), vhdl, c, cpp (`.h` too),
python, tcl (`.tcl .xdc .sdc`), bash, toml; any other file is hashed as it is. Every comment node is cut except one that carries a tool
directive (`_PRAGMA`, 94: synthesis, translate_off/on, pragma, verilator, lint_off/on, full_case, ...), and a shebang stays. HDL and C drop
trailing blanks and blank lines; python, bash, tcl and toml only on lines that held a comment. A parse with errors is accepted only for the
C-like languages and only when no cut comment starts inside a string (`_in_string`, 119-145); in every case the cut text must parse to the
same non-comment tokens, else the file is hashed raw and a line is logged. `is_doc` (50-56): `FROM`, `*.md`, and `README*`, `PROVENANCE*`,
`LICENSE*`, `LICENCE*`, `COPYING*` with no or a plain-text extension never enter a key. Commands (`main`, 248-276): `index` (`git ls-files -s`
lines with the blob id of the normalised content, `_index` 224-245), `hash-paths`, `keep`, `sha256`, `check` (every grammar loads, else exit 2:
never a silent raw key), `show`. `CODE_HASH=raw` turns the normalising off, `CODE_HASH_DOCS=keep` brings the documentation back. The install
is found through `CODE_HASH_LIBS`, else `/cache/multicore/pylibs-cpXY` (28-32); a grammar is never downloaded at run time (`_parser`, 78-91).
`ci/lib.sh`: `tree_key` (98-127) pipes `git ls-files -s` through `code_hash.py index` (109), every stage with its own `|| exit 1`, plus a
`find` list of `vendor/gideon` (111-122, MultiCore does not track it); `files_key` (135-160): `keep` (148), `hash-paths` (154).
`ci/plan.py:56-70` uses `code_hash.differs` for its "changed" decision (lane logic, not taken). `ci/key_alias.sh` (16-34): every entry with
the old and the new function, the old cache entry copied to the new name; run once on the builder before the first push (T215 D3).

**Ours.** §2: `tree_key` and `files_key` see raw bytes, so a comment moves the gateware key. K2's proof did exactly that on purpose: a comment
line in `tools/vivado_lib.tcl` gave `c64uk-0c4de08bd9d427c4` and a Vivado run (K2 §8).

**Take.** `ci/code_hash.py`, `ci/codehash-requirements.txt`, `ci/install_codehash.sh` (a pip `--target` directory for a machine without the
images: the Mac) and `ci/test_code_hash.py` unchanged, with a `PROVENANCE:` header line. `tree_key` and `files_key` in MultiCore's form
without its `vendor/gideon` find block and its `cores/*/logo`, `cores/*/app` excludes (our `vendor/gideon` is tracked and in
`GATEWARE_SPECS`; `GATEWARE_SPECS` stays as it is). `ci/test_key_failstop.sh` adapted (it plants `vendor/gideon` files for that block).
`key_alias.sh` does not fit: the "cache" that decides our Vivado run is a release in `trx64mc-builds` (`ci/order.py:117`), not a directory:
`ci/key_alias.py`, new (§6).

**The old keys stay reachable.** With `CODE_HASH=raw CODE_HASH_DOCS=keep`, `index` passes every line unchanged (`want` stays empty,
`code_hash.py:227-231`), so `tree_key` gets the same bytes as today. `hash-paths` gives git's blob id of the raw bytes, which is what
`git hash-object` gives for a regular file; our tree has no symlink and no gitlink (`git ls-files -s`: no mode 120000 or 160000) and no
`.gitattributes`, so `hash-object` applies no filter and `files_key` is the same too. Proven in the build (§9 step 18, MultiCore's scenario h).

**What normalising covers here.** Of the gateware key's 433 files, 338 have a grammar (161 `.vhd`, 101 `.v`, 45 `.sv`, 8 `.vh/.svh`, 6
`.xdc`, 6 `.py`, 2 `.tcl`, 2 `.sh`, 7 C/C++), 13 are documentation (`cores/icepi/LICENSE`, `ORIGIN.md`, `vicii-kawari/PORT.md`, the
LICENSE files of reDIP, hdmi, usb_hid_host, vicii-kawari, hdmi_enc, `vendor/gideon/LICENSE.txt`, `6502n/README.md`; no Tcl of the build
reads one: `designs/c64_kawari/build.tcl` and `tools/vivado_lib.tcl` name none outside comments, checked again in the build), the rest
(`.patch`, `.mem`, `.diff`, `.vi`, `.bin`, ...) stays raw. No PSL comment (`-- psl`) in `designs cores vendor/gideon`; the 39 lines there
with `translate_off`, `synthesis keep`, `synthesis translate` or `pragma` are kept by `_PRAGMA`. Known limit (MultiCore D2): a Tcl file whose parse has errors is hashed raw,
so a comment there still moves the key.

### 3.2 T174 D5: records of what a bench reads

**MultiCore.** `ci/simreads.c` wraps `open`, `open64`, `openat`, `openat64` (76-103), `fopen`, `fopen64` (104-111) and `opendir` (112-117);
`note` (60-72) appends one root-relative line per path below `SIM_READS_ROOT`: `<path>` read, `?<path>` looked for and absent (ENOENT),
`@<dir>` listed. `.` and `..` are resolved as text against the cwd or `/proc/self/fd/<dirfd>` (35-58): Linux only. `ci/sims.sh` builds it
with gcc at its start (96-106); when it does not build it says so and every bench keeps the key kind it has today. Every bench runs under the
preload, python with `PYTHONDONTWRITEBYTECODE` so that it reads its sources (359-368). `ci/simreads.py`: `normalize` (87-106) keeps tracked
files, absent paths in tracked directories and listed tracked directories, and counts a read of a pinned ROM as `ci/roms.txt` (78-84, 98);
`lines` (70-75) is the committed `ci/sims.reads` united with the runner's copy; `extra` (109-119): whether each absent path is tracked now and
the names in each listed directory. `declare_specs` (146-167): a bench with a record is `recorded` and keyed by the record's files;
`bench_key` (189-202) adds the hash of `extra`. A PASS without a record makes the run's reads the runner's record and the marker goes under
that key, "record taken" (371-378); a recorded bench that read more extends the runner's copy and its marker goes under the extended key
(391-410); a run whose log is empty is never cached. `--key` (290-296) prints the keys; `--record [--record-seconds N]` (300-322) runs a
bench in a clean copy of every tracked file under the preload and writes its block of `ci/sims.reads`. `tools/check_sims_reads.py`: a
committed record needs `@reads` alone on the bench's `ci/sims.deps` line and the other way round, names tracked files only, and belongs to a
bench of `ci/sims.txt`. Committed records there: four (`atari_led`, `atari_machine`, `keyboard`, `neogeo_pad`); the others are runner records.

**Ours.** `ci/sims.sh:213` sets `SIM_DEPS_LOG`; only `ci/sim_iv.sh:18-20` writes to it (iverilog's `-M` list); `ci/sims.sh:218-229` leaves
a declared bench uncached when it read beyond its declaration. GHDL, Verilator and run-time reads are not seen.

**Take.** `ci/simreads.c` and `ci/simreads.py` unchanged; the D5 parts of `ci/sims.sh`; `tools/check_sims_reads.py` with its `import plan`
(18, used only for `plan.parse_sims`) replaced by a parse of `ci/sims.txt`. Not taken from MultiCore's `ci/sims.sh` (lanes and MultiCore's
other items): the plan filter (75-85), `owner_of`, `owner_core`, `experimental` (173-186; `ci/sims.lane`, `tools/core_toml.py`), the
`pipeline = false` rule (259), the red marks (460, 497-505), `image_id` (115), the `ctl| ` verdict rule (209-216; no bench of ours prints it).

Known limit (taken as it is): a record only grows. When a file it names leaves the tree, `files_key` refuses the list and the bench falls
back to the whole-tree key (`ci/sims.sh:120-124`), for good: coarse, never wrong.

### 3.3 `ci/sims.threads`

**MultiCore.** `cpus` = `nproc`, cut to the cgroup quota (57-61); the budget = `-j`, else `CI_SIMS_CORES`, else `CI_SIMS_JOBS` capped to half
the cpus (63-71); `threads_of` (245-249) reads `ci/sims.threads` (`<bench>: <n>`, no line = 1); the scheduler (432-453) starts the next
bench, longest timeout first, when its threads fit into what is left; a bench wider than the budget runs alone. Its file counts what a
bench keeps running (xargs `-P`, `JOBS`, background jobs), not the `-j` of a Verilator build that only its first minutes use.

**Ours.** `xargs -P "$jobs"` (`ci/sims.sh:257`), `jobs` = `-j`, else `CI_SIMS_JOBS` (`matrix.yml:435`: `nproc`), else 3 (`:39`); tier 2 capped at
`TIER2_JOBS=4` (`:56-60`); a listed timeout of `SOLO_TIMEOUT=2400` s or more runs alone, after the others (`:65,251-262`). The lines for our
benches: §7.

### 3.4 TRX64-Ultimate 7ae6396 and fef6947

fef6947: `text_geom` 1800 -> 2400 s, so it runs alone (it runs three simulations itself); `dbgsess` is not ours. 7ae6396: `ci/sims.sh` takes
`CI_SIMS_TMO_PCT` (default 100, digits only, else exit 2), `run_one` multiplies every timeout by it and prints the result at the start, the
workers get it exported; the solo choice stays on the listed value; `matrix.yml`'s sims job sets 150. **Take** both: `text_geom` 2400 in
`ci/sims.txt`, the percentage in `ci/sims.sh`, 150 in the sims jobs of `matrix.yml` and `nightly.yml`. A timeout is no part of a bench key
(§2), so neither change reruns a bench.

## 4. Where the keys are computed after K3, and how tree-sitter gets there

| Place | Image, Python | tree-sitter there today | After K3 |
|---|---|---|---|
| dispatch, bits, core (prerelease: no key) | `trx64u-build@sha256:706a976b…` (ubuntu:22.04, Python 3.10) | yes: `/opt/codehash`, `CODE_HASH_LIBS` and `TREE_SITTER_LANGUAGE_PACK_CACHE_DIR` set (MultiCore `ci/build/Dockerfile:38-44`) | nothing to do |
| lint, sims, nightly | `trx64u-sim@sha256:3e366a08…` (ubuntu:24.04, Python 3.12) | yes: the two pins installed system-wide, grammars in `/opt/tslp-grammars` (MultiCore `ci/sim/Dockerfile:27-30`) | nothing to do |
| hz_publish | `ubuntu-latest`, no container (`matrix.yml:339`) | no | Q4 |
| hz_vivado, `vivado_build.sh:62` (`ci/keys.sh` on the server's host) | ubuntu-24.04 (TRX64-Ultimate `ci/ephemeral/snapshot.sh:92`), Python 3.12 | no | `ci/keys.sh` runs inside vivado-env as well, with the libraries mounted (Q3) |
| hz_vivado, `ci/bitstream.sh:35` in vivado-env:2024.1 | Python 3.10, no pip (MultiCore T215 D2) | no | Q3 |
| the builder, key code of our trusted ref | MultiCore's; MultiCore's own key code calls `ci/code_hash.py` (its `ci/lib.sh:99`), and its `ci/test_keys.sh:20-30` runs that code the builder's way from a list holding `ci/code_hash.py`; the builder's real lists (`trx64mc-builder`) are not readable here | MultiCore's keys need them | our row's list (`keycode-uk.txt`) must name `ci/code_hash.py` (Q2) |
| the builder, `ci/bitstream.sh` in vivado-env | Python 3.10 | `/cache/multicore/pylibs-cp310` (T215 §5), seen when `/cache` is mounted (our `heavy_lock` takes `/cache/heavy.lock` there, `ci/lib.sh:158-166`) | `code_hash.py`'s default path is that directory; confirm with MultiCore (Q2) |
| the Mac (lint, the build's proofs) | Python 3.12 | no | `ci/install_codehash.sh <dir>`, then `CODE_HASH_LIBS=<dir>` (`python3 -I` ignores the user site); both pins have macOS arm64 wheels (PyPI) |

Which Dockerfile the digests are: MultiCore 8aae4771c (2026-11-20 13:10) put both digests into its workflows; `ci/build/Dockerfile` last changed
in 1a23bf99e (12:58 the same day), `ci/sim/Dockerfile` in 7737ff284 (2026-11-14), both built by MultiCore's `ci-images.yml`. Read from the code,
not run here (no Docker on this Mac); the build's first CI run shows it (`code_hash.py check` is the first step of every key).

The options and what each costs:

- **Q3, Vivado on Hetzner.** (a) The dispatcher (build image) packs `/opt/codehash` into an artifact `codehash-cp310` when Vivado runs on
  Hetzner and an entry is missing; hz_vivado downloads it and `vivado_build.sh` mounts it read-only into vivado-env for `ci/keys.sh` and
  `ci/bitstream.sh` (`CODE_HASH_LIBS`, `TREE_SITTER_LANGUAGE_PACK_CACHE_DIR`). Cost: an artifact of some MB, seconds; the very bytes the
  dispatcher used. (b) The server pulls `trx64u-build` and copies `/opt/codehash` out: no artifact, one image pull per new server (the image
  holds a RISC-V toolchain; size not measured), inside the hour the server is paid for anyway. (c) The Vivado snapshot carries the libraries:
  TRX64-Ultimate's snapshot, their change. With all three: the language pack's wheel is `manylinux_2_34` (PyPI), so vivado-env needs glibc
  2.34 or newer (Ubuntu 22.04 has 2.35; MultiCore loads the same pins in vivado-env on the builder); `code_hash.py check` fails before
  Vivado starts if not.
- **Q4, hz_publish** (`ci/publish_bits.py` checks the entries against `ci/keys.sh`). (a) The job runs in the `trx64u-build` container (with
  the "Container paths and git" step of the other jobs): one image pull on a GitHub runner, under a minute. (b) A pip `--target` install of the
  pins and a grammar download on the runner every run: a network fetch at run time, the thing `code_hash.py` refuses to do itself.
- GitHub's `actions/cache` for the libraries: not needed, the images carry them.

## 5. MONEY RISK

**What moves.** K3's `tree_key` hashes normalised blob ids and leaves documentation out. 338 of the gateware key's 433 files and its 13
documentation files change the hashed text, so `c64uk-<K>` moves for every tree, unchanged gateware included. Every bench key moves too
(`files_key`; `KEY_EPOCH` is raised as well, §9 step 7).

**What a moved key costs.**
- Gateware: `ci/order.py:117` finds no release `uk-bit-c64uk-<new>`, so `missing=true`. `VIVADO_HOST` is `hetzner` now (run 46944339525,
  2026-12-02 18:49 UTC, ran hz_start, hz_vivado and hz_publish). On a push of Alex's account the job approve is skipped (`matrix.yml:132`) and
  hz_start starts or takes the server (`:148-152`): one started CCX23 hour, EUR 0.1378 net (K2 §6), Vivado about 15 min (hz_vivado of run
  46944339525: 14 min 37 s). With `VIVADO_HOST=builder` the builder would build (no money), but before Q2 it cannot compute the new key: our
  `ci/lib.sh` calls `ci/code_hash.py`, which the builder's copied key code would lack, and `code_hash.py check` failing makes `ci/keys.sh` fail;
  what the builder then does is not readable here (its code is MultiCore's).
- Benches: all 41 run once on GitHub's hosted runner; the repository is public, so no money (K2 §6), but more than an hour and a half (the
  tier-2 sims job of run 46944339525 was still running after 87 min) and only kept when the job's cache is saved (Q9).
- GitHub's `bit-<entry>` cache misses once: `ci/fetch_bits.py` downloads the release (seconds).

**What K3 does so that the first push after it starts no Vivado for unchanged gateware.**
1. K3 changes no path of `GATEWARE_SPECS` (it touches `ci/`, `.github/`, `docs/`, `tools/check_sims_reads.py`; `tools/` is in the key only with
   `vivado_lib.tcl`, `vendor_gideon.sh`, `patches/gideon`). So the raw key of K3's tree is the raw key of the `main` it starts from, whose release
   exists (checked before the push, below).
2. `CODE_HASH=raw CODE_HASH_DOCS=keep ci/keys.sh` reproduces today's name bit for bit (§3.1); proven in the build against `main`'s `ci/lib.sh`.
3. **The alias (Q1, recommended (a)).** `ci/key_alias.py` (§6) copies the builder's release `uk-bit-c64uk-<raw>` to `uk-bit-c64uk-<new>` in
   `trx64mc-builds`, byte for byte, before the first push of any K3 commit (a branch push runs the pipeline as well). Then `ci/order.py` finds
   the release, `missing=false`, no work order, no server; the bits job fetches it as any release.
4. **The guard (in every variant of Q1).** `ci/order.py` computes, for each missing entry, the raw name of the same tree; when that release is
   published, the dispatcher stops red with both names and "ci/key_alias.py --from <raw> --to <new>": no work order, and hz_start does not run
   (it needs the dispatcher green, `matrix.yml:149`). So a wrong alias costs a red run, never a server.
5. **The steps, in this order.** (i) K3 committed on a branch from `main`; `git diff --name-only main -- <GATEWARE_SPECS>` empty. (ii) The raw
   release published: `CODE_HASH=raw CODE_HASH_DOCS=keep ci/keys.sh` -> `uk-bit-c64uk-<raw>` exists in `trx64mc-builds`. (iii) The new name:
   `ci/keys.sh` on the Mac with `CODE_HASH_LIBS` (MultiCore measured the same keys on Mac arm64 and on Linux, T215 §5). (iv) Alex's go, then
   `ci/key_alias.py --apply` with `BUILDS_TOKEN` from his `gh` login (never printed). (v) The push (with `[sims]`, so the first run takes the
   bench records). The dispatcher's summary then says "Vivado is not needed for this commit: c64uk-<new> is released already"
   (`matrix.yml:112`). (vi) If the Mac's name was wrong, the guard stops the run red and names CI's name: `ci/key_alias.py --from … --to …
   --apply`, then the run again; still no server.
6. `VIVADO_HOST` stays `hetzner` until MultiCore's builder computes the new key (Q2); switching to `builder` before that makes a run with a
   missing entry fail at the builder (no money, a red run).
7. Later: another branch that was built before K3 and merges K3 without a gateware change has a released raw name: the guard stops it red, an
   alias fixes it (free). An upgrade of either pin moves every key again (MultiCore T215 D2): the same alias, decided with Alex then.
8. The Hetzner part of K3 (Q3) first runs with the next real gateware change, which pays its hour anyway; a defect there fails before Vivado
   (`code_hash.py check`) and the fix takes the same server again while its paid hour has room (K2's lease).

## 6. `ci/key_alias.py` and the guard

- `ci/key_alias.py [--apply] [--from ENTRY --to ENTRY]`: without names it computes both for this checkout (`CODE_HASH=raw CODE_HASH_DOCS=keep
  ci/keys.sh` and `ci/keys.sh`); with names it needs no tree-sitter. It reads `uk-bit-<from>` (public read): published, `SHA256SUMS` present,
  every asset's SHA-256 equal to GitHub's digest and to `SHA256SUMS` (the checks of `ci/fetch_bits.py:136-172`). `uk-bit-<to>` published already:
  "present", exit 0; a draft of it: stop. Else, with `--apply`, the release `uk-bit-<to>` in `publish_bits.py`'s form (a draft first, every
  upload's digest compared, `SHA256SUMS` last, then a published pre-release, not latest; `ci/publish_bits.py:146-199`) holding the same assets
  unchanged; its body names the source tag and K3. Without `--apply` it prints what it would do. `BUILDS_TOKEN` is read from the environment and
  never printed. The assets stay as the builder made them: `key` names the raw key and `from` the commit it was built from; nothing that
  fetches a release reads `key` (`ci/fetch_bits.py`, `ci/lane.sh`).
- The guard in `ci/order.py`: `ORDER_RAW_KEYS` (tests) or `CODE_HASH=raw CODE_HASH_DOCS=keep ci/keys.sh`, one more release lookup per missing
  entry; exit 1 with the message of §5 step 4.
- Tests: `ci/test_builds.py`'s fake API: alias present, alias made (same assets, same digests, published, not latest), source missing, source a
  draft, a digest that differs (refused, the draft deleted), the guard red with both names, the guard silent when the raw release is absent too.

## 7. The benches

**Simulators** (the tools each command and its scripts call):
- iverilog (24): `trx_io`, `keyboard`, `app_i2c`, `bling`, `bling_io`, `case_leds`, `mig_arb`, `reu_map`, `hdmi_timing`, `mode_req`, `tmds_rep`,
  `sock_audio` (`ci/sim_iv.sh`), `scaler`, `avout`, `kw_eeprom`, `text_geom`, `still60`, `pixlayer`, and the six of `sim/ddr2/run.sh`
  (`ddr2_cal`, `ddr2_arb`, `ddr2_refresh`, `ddr2_ctrl`, `cal_equiv`, `ddr2_traffic`); iverilog with python: `cart_unit`.
- GHDL (7): `dcache`, `uci`, and with python `rvmul`, `dma_bus`, `flash_boot`, `flash_gate`, `eth` (with make); GHDL with iverilog: `drive_mem`.
- Verilator (8): `uci_core`, `steal`, `reu`, `turbo`, `slot`, `ultsys`, `input`, `redip_new`; all but `redip_new` also run GHDL, python
  (`tools/rom2mem.py`) and some 64tass (`slot`, `ultsys`, `turbo/run.py`) in their build scripts; `input` runs a GHDL bench first.

**The preload in trx64u-sim.** Every tool there is dynamically linked: Ubuntu's packages (gcc, make, python3, 64tass, binutils), the models
Verilator and GHDL build with the system compiler, and the OSS CAD Suite tools, which run through the suite's own dynamic loader (`PATH` =
`/opt/oss-cad-suite/bin`, MultiCore `ci/sim/Dockerfile:40`); that loader honours `LD_PRELOAD` too. Evidence from code and data, not from a run
here: MultiCore's committed records were taken under this preload in `trx64-sim-env:4`, the same OSS CAD Suite 2026-09-27 as `trx64u-sim`:
`atari_machine` (GHDL) names 65 `.vhd/.vhdl` files, `neogeo_pad` (Verilator) the directories of its `-y` search and two `.mem` files read at run
time. No static binary is known; one would only leave its own reads out. gcc: the image installs `g++` (MultiCore `ci/sim/Dockerfile:21`),
whose Ubuntu package depends on `gcc`; if `simreads.c` does not build, `ci/sims.sh` says so and every bench keeps today's key kind.

**Records: where they are made.** LD_PRELOAD is Linux: macOS has no `LD_PRELOAD` (its `DYLD_INSERT_LIBRARIES` is cut by SIP for system
binaries) and no `/proc/self/fd`, which `simreads.c` reads for `openat`; this Mac has no Docker either. So records are made in CI: every bench
runs under the preload, and its first PASS writes the runner's record into the sims job's cache (`$CI_SIMS_OK/../reads/<bench>`, inside
`ci-cache`), with the marker under the recorded key; nothing to commit (Q7). Committed records (`ci/sims.sh --record`) need a Linux machine
with the sim image. The first K3 run with `[sims]` takes all 41; they survive only if the job's cache is saved (Q9: `pixlayer` FAILs today,
K1 §5 2026-11-30, and `actions/cache` saves in its post step only when the job succeeded).

**`ci/sims.threads`** (MultiCore's rule: what the bench keeps running, read from its scripts):

| Bench | Threads | Why (code) |
|---|---|---|
| `scaler` | 3 | `JOBS=3` (`ci/sims.txt:34`) -> `jobs=${JOBS:-4}` (`sim/scaler/run.sh:18`), `xargs -P "$jobs"` vvp runs (`:38`) |
| `text_geom` | 3 | `JOBS=3` (`ci/sims.txt:44`) -> `xargs -P "${JOBS:-4}"` vvp runs (`sim/text/run.sh:14`) |
| every other bench | 1 (no line) | no `xargs -P`, no background job; `JOBS=3` of `uci_core`, `steal`, `reu`, `turbo`, `slot`, `input` reaches only `verilator --build -j ${JOBS:-1}` (`uci/build_core.sh:69`, `steal/build.sh:67`, `reu/build.sh:67`, `turbo/build.sh:73`, `slot/build.sh:66`, `input/build_core.sh:59`), the model runs as one process |

Both 3-thread benches are in the solo lane under Q5 (a) (`scaler` 3600 s, `text_geom` 2400 s after fef6947), so on GitHub's 4-cpu runner the
file changes nothing today; it counts as soon as a bench with threads of its own runs beside others. The Verilator builds at `-j 3` of
`uci_core`, `steal`, `reu` and `input` share the first minutes of the parallel lane as they do now (`turbo` and `slot` run alone: 3600 s).

## 8. Tests, lint, documentation

- **Taken:** `ci/test_code_hash.py` (MultiCore cases a-k: comments in HDL, C, Tcl/sh/py/toml; markers in strings; the mutant stripper; pragmas
  kept; literal whitespace; multi-line comments and continuations; symlinks; documentation), `ci/test_key_failstop.sh` (adapted), the selftest of
  `tools/check_sims_reads.py`.
- **`ci/lint.sh tree`:** `python3 -I ci/test_code_hash.py`, `bash ci/test_key_failstop.sh`, "keys: the builder's way" (`ci/keys.sh`,
  `ci/lib.sh`, `ci/code_hash.py` alone in a folder, `--data` a checkout of HEAD: the same name as `ci/keys.sh`; MultiCore `ci/test_keys.sh` case
  7), the existing "keys" check, `ci/test_builds.py` with §6's cases. MultiCore runs its two tests by hand; here lint runs them (seconds).
- **`ci/lint.sh bits:c64_kawari`:** `tools/check_sims_reads.py --selftest` and the tree check; `ci/sims.threads`: every line `<bench of
  ci/sims.txt>: <n >= 1>`.
- shellcheck, ruff, `py_compile` and the public-tree check cover the new files through their globs (`ci/lint.sh:53-57,98`).
- **Documentation in the same build:** this spec (status, history), the TODO row; the headers of `ci/sims.sh`, `ci/sims.deps` (`@reads`; "the
  bench's line" is wrong today: the key holds its name and command, not its timeout), `ci/keys.sh:10-12` (the builder's key code gains
  `ci/code_hash.py`), `ci/lib.sh:47-49,57-64,96-108`, `ci/lane.sh:75-76` ("the key hashes blob ids": wrong after K3), `ci/bitstream.sh:8-12`,
  the comments of `matrix.yml`'s sims job (`:401-402`: the markers are kept only when the job is green); `BUILD.md:17-20` (its CI paragraph
  describes the Gitea stages; rewritten for the GitHub matrix and "a comment or a documentation file moves no key"); `PROVENANCE.md` (the
  files taken from MultiCore, their commit).

## 9. Plan (one build, then fix what fails)

1. `ci/code_hash.py`, `ci/codehash-requirements.txt`, `ci/install_codehash.sh`, `ci/test_code_hash.py` from MultiCore 07729bd58, unchanged but for
   the header lines (SPDX, `PROVENANCE:`).
2. `ci/lib.sh`: `tree_key` = `code_hash.py check`, then `git ls-files -s -- "$@" | code_hash.py index` and `KEY_EXTRA`, each stage failing the
   key; `files_key` in MultiCore's form (`keep`, `hash-paths`, fail-stop). `GATEWARE_SPECS`, `gateware_key`, `tool_versions` unchanged.
3. `ci/test_key_failstop.sh` adapted (no `vendor/gideon` block).
4. `ci/keys.sh`: header (the builder's key code: `ci/keys.sh`, `ci/lib.sh`, `ci/code_hash.py`).
5. `ci/order.py`: the guard (§6); `ci/test_builds.py`: its cases.
6. `ci/key_alias.py` (§6) and its cases in `ci/test_builds.py`.
7. `ci/sims.sh` in MultiCore's form for D5 and the budget, without the parts of §3.2 "Not taken", with ours kept: the whole-tree specs
   `designs cores vendor tools ci`, `--check-deps`, the ROM gate, `KEY_EPOCH` raised to 2 (benches now run under the preload); the label
   `trx64-sim-env:4` in the key becomes `trx64u-sim` (the image the benches run in; free now, every key moves anyway); TRX64-Ultimate's
   `CI_SIMS_TMO_PCT`; the solo rule as Q5 decides (recommended: a listed timeout of 2400 s or more costs the whole budget; one queue, longest
   first, so the long ones now run first); `TIER2_JOBS` goes (the budget covers it); `--limit` as Q10 decides.
8. `ci/simreads.c`, `ci/simreads.py` unchanged; `ci/sims.threads` (§7); `ci/sims.reads` only if Q7 (b); `tools/check_sims_reads.py` without
   `plan.py`.
9. `ci/sims.txt`: `text_geom` 2400 (fef6947). `ci/sims.deps`: header (`@reads`).
10. `ci/lint.sh`: §8.
11. `ci/lane.sh` `changed`: `gateware=yes` only when a file of `GATEWARE_SPECS` differs after `code_hash.differs` between base and HEAD (the
    blobs from git), so the printed answer agrees with the key; its comment fixed.
12. `matrix.yml`: sims job `CI_SIMS_TMO_PCT: "150"`, `CI_SIMS_CORES` per Q6, its cache through `actions/cache/restore` and
    `actions/cache/save` with `if: always()` per Q9 (pinned as the other actions); dispatch: the artifact `codehash-cp310` per Q3; hz_vivado:
    its download; hz_publish: the build container per Q4. `nightly.yml`: the same sims settings.
13. `ci/ephemeral/vivado_build.sh`: `ci/keys.sh` and `ci/bitstream.sh` in the image with the libraries mounted (Q3).
14. `tools/check_workflows.py`: whatever its rules need for steps 12 (a container on hz_publish, the new action steps); its selftest.
15. Documentation of §8.
16. Ask MultiCore (Q2, through Alex): `ci/code_hash.py` into `keycode-uk.txt`; the pins in the environment of our key code; `/cache` with
    `pylibs-cp310` in the vivado-env container of our row.
17. Commit only K3's paths.
18. Proofs before the push (the Mac, `CODE_HASH_LIBS` from `ci/install_codehash.sh`): old `ci/lib.sh` (`main`) and new with `CODE_HASH=raw
    CODE_HASH_DOCS=keep` give the same `c64uk-<K>` and the same `files_key` for every bench's specs (h); a comment line in a `.v` and in a
    `.vhd` of `GATEWARE_SPECS` leaves `c64uk-<K>` as it is (a); an operator change moves it (b); an edit of `cores/icepi/ORIGIN.md` leaves it
    (k); `ci/test_code_hash.py`, `ci/test_key_failstop.sh`, `ci/test_builds.py`, `tools/check_sims_reads.py --selftest`; `ci/lint.sh tree` and
    `bits:c64_kawari`; `ci/sims.sh --key` for some benches. The preload cannot run on the Mac: it is proven by the first CI run.
19. The alias and the push: §5 step 5 (Alex's go for the release copy). The first run: the dispatcher "Vivado is not needed", every bench
    "(record taken)" or FAIL, the cache saved (Q9). A second `[sims]` run: cached PASS for every bench that passed.

## 10. Decisions for Alex

1. **Q1, the bitstream at the key change (money).** (a) Once, before the first push: `ci/key_alias.py` copies the builder's release of the
   raw key to the new name (Alex's go and token), with the guard of §6 as the net. (b) Automatic: `ci/order.py` counts the raw key's
   release as present and `ci/fetch_bits.py` restores it under the new name: no write, nothing on the Mac, two keys every run, and how the
   builder treats such an entry when it serves the run is not readable here. (c) No alias: one Vivado run, one Hetzner hour (EUR 0.1378 net).
   Recommended: (a), MultiCore's way, every party sees a real release under the new name.
2. **Q2, MultiCore's builder.** (a) Alex asks MultiCore to add `ci/code_hash.py` to our row's key code list and to confirm the pins in that
   environment and `/cache/multicore/pylibs-cp310` in our row's vivado-env container; `VIVADO_HOST` stays `hetzner` until then. (b) K3 keeps
   the gateware key raw until the builder follows (only the bench keys hash code; narrower than the scope Alex gave). Recommended: (a).
3. **Q3, tree-sitter for Vivado on Hetzner.** (a) The dispatcher hands the build image's `/opt/codehash` over as an artifact. (b) The server
   pulls `trx64u-build` and copies it out. (c) TRX64-Ultimate's Vivado snapshot carries it. Recommended: (a).
4. **Q4, the key in hz_publish.** (a) The job runs in the `trx64u-build` container. (b) pip install and grammar download on the runner each
   run. Recommended: (a).
5. **Q5, the long benches.** (a) The solo rule stays (Alex 2026-11-01: *"Die Langlaeufer nur alleine und nicht parallel"*; TRX64-Ultimate
   moved `text_geom` there on 2026-12-01): a listed timeout of 2400 s or more runs alone, inside the thread budget. (b) MultiCore's form only,
   threads decide, the long ones run beside others. Recommended: (a).
6. **Q6, the core budget on GitHub's runner.** (a) All its cpus (`CI_SIMS_CORES=$(nproc)`, 4): the hosted job has the machine to itself.
   (b) MultiCore's default, half the cpus (2): it protects a builder that runs Vivado beside the benches. Recommended: (a).
7. **Q7, records in the tree.** (a) Runner records only (automatic, in the sims cache; no `ci/sims.reads` at first). (b) Commit records for
   every bench (`ci/sims.reads`, `@reads` lines), recorded on a Linux machine with the sim image. Recommended: (a).
8. **Q8, the bench markers at the switch.** (a) Not migrated: the first `[sims]` run after K3 runs all 41 once and takes their records
   (GitHub time, no money). (b) Alias the markers too: no run, and a bench gets its record only when a change makes it run. Recommended: (a).
9. **Q9, the sims cache of a red job.** (a) Saved always (`actions/cache/save`, `if: always()`): a marker or a record exists only after a
   PASS, so keeping them is safe, and while `pixlayer` FAILs nothing else is ever kept. (b) As now: saved only when every bench passed.
   Recommended: (a).
10. **Q10, `ci/sims.sh --limit`** (MultiCore T174 D5.3: the minutes the benches that would run may take). (a) Not taken: nothing here would
    use it (the sims job has `timeout-minutes: 350`). (b) Taken and wired as the timeout of the step "Benches". Recommended: (a).

## 11. Found beside K3

- `pixlayer` FAILs (K1 §5, 2026-11-30, twice), so every `[sims]` job is red: `actions/cache` keeps no marker, every `[sims]` run runs all 41
  benches, and the bitstream lane is skipped after it (`matrix.yml:456`). Q9 fixes the first part; the bench itself is K1's.
- `matrix.yml:401-402` says the PASS markers are kept in GitHub's cache: only for a green job.
- `ci/sims.deps:9-10` and `ci/sims.sh:18-19` say the key holds the bench's line of `ci/sims.txt`; the code (`ci/sims.sh:125`) takes its name and
  command, not its timeout.
- `BUILD.md:17-20` describes the Gitea stages (package, the generic package); the CI is the GitHub matrix since U20.

## 12. Status and history

- 2026-12-02: Alex: "von FW und MC bitte mal die neuen Bench algos holen" and "Ja bitte" to the scope (§1). Spec written from MultiCore
  `origin/main` 07729bd58 (T215, T174 D5 and their code), TRX64-Ultimate 7ae6396 and fef6947, and this repository at 695cd23. Read on GitHub
  (read only): run 46944339525 (`[sims]`, Vivado on Hetzner 14 min 37 s; its tier-2 sims job still running after 87 min). Nothing built.
