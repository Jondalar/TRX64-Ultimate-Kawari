# K2 — the bitstream's Vivado switchable between our builder and a rented Hetzner server

**Status:** 🔨 built 2026-12-01 on branch `k-hetzner` (from `main` 07371e1), ported from TRX64-Ultimate's U27 (branch `u27-hetzner`,
45ee98e, not merged there yet): workflows, scripts, tests and these docs; the local checks pass (§5). Proven on Hetzner 2026-12-01 in run
46717961939: parity with the builder's release, and the pipeline end to end with the server deleted by the keeper (§8). Not on `main` yet:
until the merge the switch is the repository variable `VIVADO_HOST`, set by hand (D1), and neither the switch workflow nor the hourly sweep
can run (GitHub runs a dispatch and a schedule only from the default branch).
**Repo:** TRX64-Ultimate-Kawari (`.github/workflows`, `ci/`, `ci/ephemeral/`, `tools/check_workflows.py`); the Hetzner project and its Vivado
snapshot `vivado-env:2024.1`, both shared with TRX64-Ultimate; the GitHub App `trx64-hetzner-vivado` (installed on this repository and on
trx64mc-builds; repository variable `EPH_APP_ID`, secrets `EPH_APP_KEY`, `HCLOUD_TOKEN`).
**Number:** K2 (registry: the TODO table in `TODO.md`). **Decided by:** [K1](K1-kawari-core.md) D22, which supersedes K1.2's "Hetzner out" (D5)
for this feature.

Open (one line, as in the TODO table): none

## 1. Origin

Alex, 2026-12-01 (through the TRX64U-FW session; K1 D22): *"Also am liebsten umschaltbar .. wenn der Builder voll ist oder ich Ruhe brauche
im Arbeitszimmer, dann Hetzner"* (switchable: Hetzner when the builder is busy or the room needs quiet); *"von Hand ist ok, aber halt so dass
ich Laie das finde und verstehe"* (by hand, findable and understandable for a non-expert); a server stays up to minute 55 of its paid hour,
past an hour to 1:55 and so on; *"ein Server pro Repo"*. Here: *"Ja darfst du. Leg los."*

## 2. Decisions

U27's decisions hold here with their numbers (the code's comments name them so):

- **D1 (Alex): the switch, by hand.** A workflow in the Actions tab, **"Vivado: Builder oder Hetzner"** (`vivado-host.yml`, a dropdown
  `builder` / `hetzner`; its name and texts are German, as Alex reads them, and the same as TRX64-Ultimate's). It writes the repository
  variable `VIVADO_HOST` (unset = `hetzner` since [K16](K16-both-parts.md), before that `builder`) with an installation token of the App, which needs the repository permission **"Variables: Read
  and write"** (§7). Every pipeline run says at the top of its summary where Vivado runs and how to switch. The workflow appears in the
  Actions tab only once it is on `main`; until then `gh variable set VIVADO_HOST --body hetzner|builder -R Jondalar/TRX64-Ultimate-Kawari`.
- **D2 (Alex): a server's life.** Hetzner bills every started hour. A server stays until minute 55 of its current paid hour, counted from its
  creation; runs in that window take it again (no new boot). A build that runs past minute 60 keeps it until 1:55, then 2:55 and so on; it is
  deleted only when idle at such a mark.
- **D3 (Alex): one server per repository.** TRX64-Ultimate and this repository each have their own; they share the Hetzner project and the
  snapshot. Every server carries its repository in a label, and every lease, teardown or sweep touches only its own repository's servers.
- **D4 (superseded 2026-12-16 by K12: a fork's pull request builds no gateware anywhere, its commit is built after the maintainer pushes it
  to a branch here): a pull request never builds on Hetzner.** With `VIVADO_HOST=hetzner` a fork's `pull_request` run builds on the builder as before (a
  pull request from a branch of this repository is the push's run). Hetzner jobs run for a push of Alex's account (actor id 682272, as job
  `approve`) or a push or dispatch after the approval at `vivado`.
- **D5: the keeper sits beside the matrix**, as job `vivado_server` of `pipeline.yml`, so Result and the pre-release never wait for it; it
  hands the server over when a newer run of its ref waits in the concurrency queue and its own Result is done (the newer run's keeper adopts it).
- **D7: the App's tokens come from `ci/ephemeral/apptoken.sh`** (a JWT signed by openssl, then the installation token): this repository's
  Actions policy runs only the actions of its SHA allowlist, so `actions/create-github-app-token` is out; `vivado_server.py` mints a new token
  when its last one is 45 minutes old (an installation token lives one hour, a keeper up to six).
- **D8 (Alex): Vivado's output live and filtered in the step log** (`ci/ephemeral/vivado_follow.py`).
- **D9: environment parity is proven on the server with known-good gateware** (`ci/ephemeral/parity.txt`, §3).

U27's D6 (TRX64-Ultimate's F-a/F-b experiment workflows) has no counterpart here: this repository never had them back (K1 D5).
This port's own:

- **D10 (this port, from the code): only what the switch needs comes over.** `ci/ephemeral/hcloud.sh` keeps create, wait, delete, list and
  image; TRX64-Ultimate's sweep by age, snapshot, delete-image and ssh-key commands stay there (the snapshot is TRX64-Ultimate's, made by its
  `ci/ephemeral/snapshot.sh`, and is never changed from here). `ci/ephemeral/ghrunner.sh` keeps reg-token, runner-data and delete (the JIT
  runner of F-a/F-b stays there). `vivado_report.py` (F-b's report) is not ported; `vivado_parity.py` carries its readers.
- **D11 (this port): this repository's servers only, in every delete path.** `vivado_server.py` selects with
  `purpose=gh-ephemeral,role=vivado-runner,repo=Jondalar.TRX64-Ultimate-Kawari`, filters the answer again by those labels and refuses a server
  named by id that does not carry them (lease, attach, keep, adopt, close, sweep); `hcloud.sh delete` takes `--repo` and leaves any server
  without `purpose=gh-ephemeral` and that repo label alone, and a selector must name both. Runner registrations are per repository on GitHub.
  Each of these has a check and a negative control (§5).
- **D12 (this port): the proof forces a new key.** `main`'s key (`c64uk-3f0f53ad0077c6ea`) is released, so a push of this branch alone would
  need no Vivado. The proof commit adds a comment line to `tools/vivado_lib.tcl` (in the key's pathspecs, not in the design) and
  `ci/ephemeral/parity.txt`; the next commit removes both, so the branch leaves `main`'s gateware and key as they are.

## 3. Design

**The switch and the summary.** The dispatcher (`matrix.yml` job `dispatch`, step "Where Vivado runs") reads `vars.VIVADO_HOST`: `hetzner`
or `builder`; unset is `hetzner`, any other value too, with a warning (K16). A `pull_request` run (a fork's) is `none` (K12; D4 put it on the builder). Its first summary line: "Vivado:
Hetzner (a rented server) (VIVADO_HOST is hetzner) · umschalten: Actions → Vivado: Builder oder Hetzner", then what this commit needs.

**The work order.** `ci/order.py` with `ORDER_HOST=hetzner` writes the builder's `work-order.json` with no entry and no lane (the builder
builds nothing for this run) and gives the dispatcher `missing` and `entries` (the missing entries, JSON) for the Hetzner jobs. With
`builder` the order is as before; `entries` is written in both cases.

**The jobs (VIVADO_HOST=hetzner, an entry missing).**
- `hz_start` (GitHub-hosted, 25 min): an App token (`apptoken.sh`: this repository, Administration: write); `vivado_server.py lease` takes this
  repository's server when it may be taken (the rules below), else: the newest snapshot of `purpose=gh-ephemeral,role=vivado`
  (`hcloud.sh image`), a registration token (`ghrunner.sh reg-token`, one hour, registers only), the user data
  (`ghrunner.sh runner-data` → `ci/ephemeral/user-data-runner.sh`), `hcloud.sh create` (CCX23 first, then CCX33; nbg1, fsn1; the labels
  below), wait until running; then `vivado_server.py attach` waits for the runner online, checks that GitHub lists exactly its one label (else
  the registration is removed and the job fails) and records its id. A failed job deletes a server it made (`hcloud.sh delete --repo`).
- `hz_vivado` (on the server's runner, `runs-on: [<its random label>]`, 120 min; no secret): the server's state (uptime, apt timers, the runner
  service's restarts), then `ci/ephemeral/vivado_build.sh` runs what the builder runs for this repository's row: `ci/bitstream.sh c64u` (every
  `designs/*/build.tcl`: `designs/c64_kawari`, XC7A50T) in `vivado-env:2024.1` (the snapshot's image, its ID checked), with the options of
  `ci/vivado.env`, the server's Vivado cache as `TRX_CACHE`, the builder's 8 threads (`general.maxThreads`; the log of the builder's
  `uk-bit-c64uk-3f0f53ad0077c6ea`: "a maximum of 8 CPUs"). `ci/bitstream.sh c64u` leaves the cache entry `c64uk-<key>`, which goes to the
  artifact `hetzner-bits`; a failed build's Vivado log and reports go to `hetzner-vivado-failed`. The live log (D8) as in U27.
  - **Parity build (D9).** When `ci/ephemeral/parity.txt` names a commit and its entry (`<full sha> c64uk-<key>`, a key the builder has
    published), the job first builds that commit's tree (`vivado_build.sh --parity`: fetched by its hash into a repository of its own),
    downloads the builder's release (its `SHA256SUMS`, then every file it lists: key, from, wns.txt, reports.tar.gz, the bitstreams; each
    checked) and `ci/ephemeral/vivado_parity.py` compares: the key, and per design (every name in either `wns.txt`, every `.bit`; none is no
    parity) WNS, LUT/FF/BRAM/DSP and the configuration data after the sync word; c64_kawari may differ in 8 bytes (its `pins.xdc` sets
    `BITSTREAM.CONFIG.USR_ACCESS TIMESTAMP`: the word and the CRC after it). The table goes to the summary, the entry to the artifact
    `hetzner-parity`; nothing is published; the verdict does not stop the commit's own build. Without the file nothing happens.
- `hz_publish` (GitHub-hosted, 20 min): an App token (trx64mc-builds, Contents: write); `ci/publish_bits.py` checks the entry (a name of this
  tree's `ci/keys.sh` and of the dispatcher's `entries`, `key`, `from` = this commit, one bitstream per `designs/*/build.tcl` and no other,
  WNS not below zero, plain files) and publishes it in the builder's form, as the builder's `uk-bit-c64uk-3f0f53ad0077c6ea` has it: tag and
  name `uk-bit-c64uk-<key>`, a pre-release on the default branch, the body "Cache entry `c64uk-<key>`, built from `<sha>` of the source
  repository. …", assets `c64_kawari.bit`, `from`, `key`, `wns.txt`, `reports.tar.gz` (members mode 644, owner 0, time 0, name order),
  `SHA256SUMS` (every other asset, name order); draft first, every digest compared, then published. A release that exists is left.
- `bits` (as before) needs `hz_publish` as well, runs in the environment `bitstreams-hetzner` (no protection rule, made by GitHub at its
  first use: the builder may be off) and fetches the release with `ci/fetch_bits.py` unchanged. With `builder` it waits at `bitstreams`.

**The server.** Labels: `purpose=gh-ephemeral`, `role=vivado-runner`, `repo=Jondalar.TRX64-Ultimate-Kawari`, `rname`/`rlabel` (runner
name `gh-vr-<run>-<attempt>` and its one label `viv-<24 hex>`), `rid` (runner id), `lease=<run id>-<attempt>` (the run that holds it),
`leased=<epoch>` (the last take), `state=closing` (while it is deleted). The user data: a power-off cap (360 min), sshd off, apt's daily
timers and unattended-upgrades off and needrestart set to list only (TRX64-Ultimate's run 46699901713 lost its runner to them mid-build),
user `runner` in the group `docker` (as good as root: the guards decide which jobs run there; no sudo), the Vivado cache
`/var/lib/gh-vivado/cache` seeded from the snapshot's `/opt/trx-cache` (TRX64-Ultimate's IP and out-of-context entries: ours build cold on
a server's first build, then stay for its later ones), actions/runner 2.338.2 (SHA-256 checked) registered once with `--labels <label>
--no-default-labels`, a systemd service; the job-started hook fails every job that is not a `push` or `workflow_dispatch` run of this
repository's `pipeline.yml`, before its first step; cloud-init's copies of the user data are removed after the registration. No Hetzner token
on the server.

**The keeper** (`pipeline.yml` job `vivado_server`, GitHub-hosted, 350 min, `always()`, every run but a fork's; `vivado_server.py keep`): it
waits for its run's `hz_start` (when its run builds on Hetzner), holds the servers whose lease is its run and adopts this repository's servers
whose holder run is over, sleeps to their next minute 55 and decides there: idle → runner registration removed, server deleted (the summary
gives the started hours and the cost); busy → kept to the next minute 55. It leaves a server a live run holds to that run's keeper. It ends
when it holds nothing and its start job is over, or hands over (D5). Its summary lists what is left ("No server of … is left"); a keeper
that found nothing writes no summary and says "No server of … is left." in its log. With `VIVADO_HOST` unset or `builder` and no server, the
keeper lists the servers once and ends: everything else of the run is as before.

**The rules** (`vivado_server.py`, constants at the top, as in U27): a mark is created + 55 min + k hours. A run takes no server less than 3
min before its next mark or less than 2 min after a mark (the keeper decides in the minute after it), none older than its cap less 75 min,
none that is not running, is closing, or whose runner is offline or never registered; it creates its own instead. Busy is: the runner runs a
job, a job of a live run waits for or runs on its label, or the last take is less than 3 min old. Labels have no compare-and-swap, so taking
and closing keep apart in time (a take writes `lease`/`leased`, waits 5 s and reads again; a close writes `state=closing`, waits 10 s, reads
again and deletes only when nothing changed and the server is still idle).

**The net.** `vivado-sweep.yml` (hourly at minute 17, from `main`; by hand too): deletes every idle server of this repository that no live
run holds, and runner registrations named `gh-vr-*` whose server is gone. Last: the server's power-off cap (an off server is still billed
until deleted).

**Workflow rules.** `tools/check_workflows.py` rule 6 lists `matrix.yml` `hz_vivado` with its exact label expression; an exception in a
workflow a pull request can reach (a called one: its caller's triggers) must carry `(github.event_name == 'push' || github.event_name ==
'workflow_dispatch')` in its `if:` and no other mention of `pull_request` there. Rule 9: a called workflow declares every secret it uses
under `on.workflow_call.secrets`, and its caller passes each one (or `secrets: inherit`); `pipeline.yml` passes `HCLOUD_TOKEN` and
`EPH_APP_KEY` to `matrix.yml` by name.

## 4. What differs from TRX64-Ultimate's U27

- The entry and the tag: `c64uk-<key>`, `uk-bit-c64uk-<key>` (`ci/pkg.env` `BUILDS_TAG_PREFIX=uk-`); one design, `c64_kawari`, whose 8
  timestamp bytes the parity allows (TRX64-Ultimate: c64_basic, ddr2_test, hdmi_test).
- D10 (the scripts trimmed), D11 (`hcloud.sh delete --repo`, the foreign-server checks), D12 (the forced key).
- The parity build downloads the builder's files from its `SHA256SUMS` (TRX64-Ultimate names its three bitstreams); the parity designs come
  from the two entries.
- `hz_vivado` 120 min (U27: 150, for c64_basic's two place/route passes; c64_kawari: about 11 min of Vivado on the builder).
- The keeper logs "No server of … is left." when it found nothing.
- `matrix.yml`, `pipeline.yml`, `ci/order.py`, `ci/test_builds.py` and `tools/check_workflows.py` are this repository's files with U27's changes
  merged in (not TRX64-Ultimate's copied over); `check_workflows.py`'s EXCEPTIONS hold `matrix.yml` `hz_vivado` only.
- The new files carry a `PROVENANCE:` line naming their TRX64-Ultimate source (Alex's code in both repositories) and what changed.

## 5. Checks

- `ci/ephemeral/test_dryrun.sh` (on the Mac; bash, curl, jq, openssl, python3 with PyYAML; no network): 110 checks, 44 of them negative
  controls (each check of a script or a workflow run on a copy with one planted fault, which must fail). hz_start's path for a new server
  (`--dry-run`): the newest snapshot, the registration token, the user data, create (the first available pair, the labels, the snapshot, no
  SSH key, IPv4 only), wait, the failed job's delete; the user data (bash -n, no `@FIELD@`, 32 KiB, the token, label, repository and cap);
  refusals (create without purpose, repository or image, a label value with "/"; nothing sent without a token). This repository's servers
  only: `hcloud.sh delete` leaves another repository's server alone and refuses a selector without this repository's term (one with it
  deletes its server and the Primary IP it left); `vivado_server.py` against a world with another repository's idle server and its runner:
  the sweep and a keeper delete only this repository's server, a lease never takes the other, attach refuses it; a keeper that found nothing
  logs that none is left. U27's checks against the `--fake` worlds (minute 55/115/175/235, reuse, the guards, no closing server, no offline
  runner, idle → deleted at 55 with its registration, busy → 115, a newer run's lease left, hand-over only after Result, adoption, a take
  during a close wins, the sweep, attach refuses a label more), the label rule (hz_vivado, `--no-default-labels`, runner-data's refusals), the
  job-started hook, the registration and App tokens (only in their files, outputs and mask lines; the JWT's RS256 signature verified; minted
  again after 45 min), no package upgrades, the live log, the parity verdict (8 bytes of c64_kawari pass; 9 bytes, the other design's byte,
  WNS, LUTs, key, a missing bitstream, no design fail); no token in any log; shellcheck.
- `ci/test_builds.py` (in `ci/lint.sh tree`): `order.py` with `ORDER_HOST=hetzner` (empty builder order, `entries`), `builder` (the order and
  `entries`), an unknown host refused; `publish_bits.py` against the fake GitHub API: the release in the builder's form (tag, name, body,
  pre-release, branch, assets, `reports.tar.gz` members, `SHA256SUMS`), `fetch_bits.py` takes it; an entry not of this tree (and
  TRX64-Ultimate's `c64u-` form), a `from` of another commit, a missing bitstream, a bitstream of no design, negative WNS, a link, no token:
  refused and nothing published; a published release left.
- `tools/check_workflows.py --selftest`: 31 planted faults, among them the exception without the event guard, with a `pull_request` term,
  without `if:`, with self-hosted, with another label, the label in another job, and rule 9's two (a secret not declared, not passed); the
  guarded exception and both passing forms of rule 9 pass.
- `ci/lint.sh tree` on the Mac: green (shellcheck over `ci/ephemeral/*.sh`, ruff, the workflow lint and its selftest, keys, the builds
  repository scripts, the public tree).

## 6. Cost

Hetzner (net, the API's prices in nbg1, TRX64-Ultimate U20 §6): CCX23 EUR 0.1378 and CCX33 EUR 0.2219 per started hour. The builder's Vivado
time for c64_kawari is about 11 min (`uk-bit-c64uk-3f0f53ad0077c6ea`'s steps); a CCX23 took 1.5 times the builder's time in TRX64-Ultimate's
F-b, and a server's first build of our gateware synthesizes `c64_core` out of context cold. A build on a new server should end well before its
minute 55: one started hour, EUR 0.1378; a second build in that window adds nothing. The snapshot (EUR 0.14 a month) is TRX64-Ultimate's.
The project's limit of 8 dedicated vCPUs fits one CCX23 per repository. The keeper and the other GitHub-hosted jobs cost nothing (public
repository). Measured in run 46717961939 (§8): a new CCX23 in nbg1, the parity build 16 min 7 s (`c64_core` synthesized out of context
cold), the new key 10 min 47 s (`c64_core` from the server's cache; the builder: about 11 min), the Vivado job 27 min 19 s; deleted by the
keeper at minute 55: one started hour, EUR 0.1378 net.

## 7. For Alex

1. **Give the App the right to write the switch.** github.com → your profile picture → Settings → Developer settings → GitHub Apps →
   `trx64-hetzner-vivado` → Edit → Permissions & events → Repository permissions → **Variables** → "Read and write" → Save. GitHub then asks
   the installation to accept it: Settings → Applications → Installed GitHub Apps → `trx64-hetzner-vivado` → Configure → accept the new
   permission. (Without it the switch workflow stops with that hint; the pipeline itself does not need it.)
2. **Merge `k-hetzner` into `main`.** Only then the switch shows up and the hourly sweep runs.
3. **Switching, from then on:** repository TRX64-Ultimate-Kawari → tab **Actions** → on the left **"Vivado: Builder oder Hetzner"** → button
   **Run workflow** → choose `builder` (our machine) or `hetzner` (a rented server, about EUR 0.14 per started hour) → **Run workflow**. The
   next pipeline run uses it; the top line of every run's summary says where Vivado runs.
4. **A server by hand** (should never be needed): the token in `HCLOUD_TOKEN`, then `ci/ephemeral/hcloud.sh list --selector
   purpose=gh-ephemeral,repo=Jondalar.TRX64-Ultimate-Kawari`; delete one with `ci/ephemeral/hcloud.sh delete --repo
   Jondalar/TRX64-Ultimate-Kawari --id ID` (and its runner in Settings → Actions → Runners).

## 8. Status and history

- 2026-12-27: Hetzner is the default everywhere, the builder only when named; both FPGA parts on the one server ([K16](K16-both-parts.md)).
- 2026-12-01: K1 D22 (Alex: "Ja darfst du. Leg los."). Built on branch `k-hetzner` from `main` 07371e1 as a port of TRX64-Ultimate's U27
  (`u27-hetzner` 45ee98e; `git diff f286b9e 45ee98e` read file by file, U27's spec and history read). `ci/ephemeral/test_dryrun.sh` 110
  checks, `tools/check_workflows.py --selftest`, `ci/test_builds.py`, `ci/lint.sh tree`: all pass on the Mac. `VIVADO_HOST` not set.
- 2026-12-01: proof on Hetzner, run 46717961939 (commit 7ef4ad9, D12: `ci/ephemeral/parity.txt` names e719ae8 / `c64uk-3f0f53ad0077c6ea`,
  a comment line in `tools/vivado_lib.tcl` moves the key to `c64uk-0c4de08bd9d427c4`). `VIVADO_HOST` set to `hetzner` 18:42:47 UTC, the
  push, back to `builder` 18:46:10 UTC (the dispatcher had read it). hz_start created server 178546313 (CCX23, nbg1, snapshot
  `vivado-env:2024.1`) at 18:43:28, its runner online, the Vivado job started 18:44:45; the apt timers off, no package upgrade (apt
  installed only the runner's `installdependencies.sh` libraries).
  Parity build of e719ae8: WNS 0.079 ns on both, LUT / FF / BRAM / DSP 28221 / 26027 / 73 / 38 on both, the configuration data after the
  sync word differs in 8 bytes (offsets 76-79 and 1846348-1846351: USR_ACCESS and the CRC after it): parity yes; nothing published. Then
  `c64uk-0c4de08bd9d427c4`: WNS 0.079 ns, published 19:12:18 as `uk-bit-c64uk-0c4de08bd9d427c4` in trx64mc-builds in the builder's form
  (pre-release, branch main, `c64_kawari.bit`, `from` 7ef4ad99, `key`, `wns.txt`, `reports.tar.gz`, `SHA256SUMS`). The bits job fetched it
  (`fetch_bits: 1 fetched`), core, emulator tests and Result green; run success. The keeper deleted the server at 19:38:48 (minute 55, one
  started hour, EUR 0.1378) and runner registration 21; the repository's runners afterwards: 0. The commit after it removes the proof files
  (key back to `c64uk-3f0f53ad0077c6ea`, released by the builder).
- 2026-12-01: Alex granted the App "Variables: Read and write"; the switch's first run 46735534006 (host builder, the value it had)
  wrote VIVADO_HOST (updated 20:15:06Z), so the App's installation token may write the variable. Open: the sweep's first scheduled run.
- 2026-12-01: the sweep's one scheduled run 46737921260 (20:27Z) ended green. Then K1 D25 (Alex: "raus aus jedem Schedule"): its
  schedule removed for about ten minutes; Alex: "Bist du irre ? soll ich arm werden ?": a server whose keeper died would be billed until
  someone deleted it (the power-off cap stops Vivado, not the bill). Schedule back, workflow re-enabled; D25 is the nightly only.
- 2026-12-16: D4 superseded by K12 (TRX64-Ultimate's U43, Alex): a fork's pull request gets host `none` and builds no gateware; the
  maintainer pushes its commit to `contrib/pr-<n>-<sha8>`, whose push run builds it as any other.
