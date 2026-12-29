# K10 — A trx64uk release goes into the core registry (trx64-mc/registry publish-entry.yml, MultiCore T239.4.5)

**Status:** ✅ on `main` (0317280): `registry.yml` on the published release; the dispatch for v0.3.1 re-pointed the entry (registry PR #11); pinned to 7f571837 (two files per release, §2); the published release v0.4.0 started it by itself, the entry has 0.4.0 for both FPGA parts (registry PR #152).
**Repo:** TRX64-Ultimate-Kawari: `.github/workflows/registry.yml` (new), `.github/workflows/pipeline.yml` (the tag job gone, header),
`ci/prerelease.sh` (its output gone), `ci/lint.sh` (workflow check: only a local `uses:` must be a file), `tools/release_trx64uk.sh` (comments).
**Number:** K10 (registry: the TODO table in `TODO.md`).
**Source (read only):** trx64-mc/registry `.github/workflows/publish-entry.yml` at 7f5718379e6a396ea02e1c0575c48f5a33a84e06 (PR #118, a
`.cor` for each FPGA part; before it 2a65fdb24316138cc145cf82806926863e7ccc28, PR #36, the input `listed`; before it d7420ea10abfd76618462859371049f34ea980a4, which refuses a pre-release or a draft, and 5663938db2bca7f919bdd478a17dfcc7d7abed52, PR #6); the calls as MultiCore sent them, 2026-12-14.

Open (one line, as in the TODO table): none

## 1. Origin

MultiCore T239.4.5, 2026-12-14. Alex first approved a registry step of this repository's own (entry generator, signing, pull request; built,
tested and dropped unpushed when the plan changed); then (Alex, via MultiCore: "if that makes more sense! stop the others") the registry got
one reusable publish workflow for every repository, and each repository only calls it after its release. trx64uk's state: maintained (Alex).

## 2. Design

Alex, 2026-12-14 (via MultiCore): "Only releases go into the registry. No pre-release stuff." So the entry points at the GitHub release of this
repository, not at the CI pre-release in the builds repository.

- `.github/workflows/registry.yml`: `on: release: published` (and `workflow_dispatch` with an input `tag`). Its one job calls
  `publish-entry.yml` pinned to its commit with `release` = the release's tag (or the input), `maintainer` Jondalar, `maintained` trx64uk,
  `app-id` the variable REGISTRY_APP_ID; `release-repository` and `project` stay at the workflow's defaults (this repository); the secrets
  REGISTRY_APP_KEY and REGISTRY_SSH_KEY by name (`secrets: inherit` does not reach a workflow of another owner). A release marked pre-release
  is skipped (`if:`); the workflow itself refuses a pre-release or a draft too.
- The release: `tools/release_trx64uk.sh --publish` makes it as a draft with every file of the tag's pre-release (trx64uk.cor, trex_crt.u2a,
  manifest.json, SHA256SUMS listing the .cor) and publishes it; it runs with a person's token (gh), and that starts the workflow (a release made
  with GITHUB_TOKEN would not). The .cor's version is the tag's x.y.z (K9).
- The tag pipeline no longer calls the registry (the job `registry` and the job `prerelease`'s output `tag` are gone).
- `ci/lint.sh` tree, check "workflow": a job-level `uses:` must exist as a file only when it is local (`./`); a workflow of another repository
  is checked by `tools/check_workflows.py` rule 4 (pinned by a full commit SHA).
- The repository allows only listed actions: the workflow at its pinned commit, and every action that workflow's own `uses:` lines name at
  their commits, must be in the list (Settings, Actions, General) before the pin lands. GitHub refuses a run of the file at startup
  (`startup_failure`) when the workflow is missing, and the publish call when one of its actions is. The pins 5663938d, d7420ea1, 2a65fdb2
  and 7f571837 are listed; for the last two also actions/checkout@3d3c42e5, actions/download-artifact@9000827c and actions/upload-artifact@cf430e03.
- `listed` (MultiCore T239.4.6 D1, D2, 2026-12-18): an entry is `hidden`, `test` or `stable`; the board's F5 Download lists stable always,
  test only with "Show test entries" (F8 tab 4), hidden never. trx64uk is `stable` (Alex, 2026-12-18: "stable"). A core the call does not
  name in its input `listed` (`<id>=<value> ...`) is stable, so the call passes no `listed`, and the entry stays byte for byte as before
  (T239.4.6 S7). The first registry commit that declares the input is 2a65fdb2 (MultiCore, 2026-12-18).

## 3. Status and history (newest first)

- 2026-12-29: done. Publishing the release v0.4.0 started `registry.yml` (run 52548329803, event `release`), green; the app opened
  trx64-mc/registry#152, the registry merged it itself. `cores/trx64uk.toml`: maintained, `[t50]` 0.4.0 (`trx64uk.cor`, 3,821,724 bytes, sha256
  839b0a8e..., idcode 0362c093) and `[t100]` 0.4.0 (`trx64uk_100T.cor`, 5,129,106 bytes, sha256 0c296fca..., idcode 03631093).
- 2026-12-29: pin 2a65fdb2 -> 7f571837 (registry PR #118: the entry carries a t50 and a t100 part), Alex's go; added to the allowed-actions list first.
  The workflow file is the same byte for byte, so its actions are listed already; what is new is the registry's code at that commit.
- 2026-12-18: pin d7420ea1 -> 2a65fdb2 (registry PR #36: the inputs `listed` and `cor-artifact`, `release` no longer required; our
  inputs and secrets unchanged), Alex's go; 2a65fdb2 added to the allowed-actions list first. The three actions 2a65fdb2 itself uses
  (checkout 3d3c42e5, download-artifact 9000827c, upload-artifact cf430e03) were missing, and the publish call at the next release would
  have been refused; MultiCore added them (13 patterns). Unproven until the next published release.
- 2026-12-18: `listed` (MultiCore T239.4.6): trx64uk is `stable` (Alex). Nothing changed in `registry.yml`; the pin moves when the registry
  declares the input (§2).
- 2026-12-14: main run 49401726988 green (pre-release `uk-main-03172802`, version `0.3.2-dev+03172802`). Dispatch of `registry.yml` with tag
  v0.3.1 (run 49401768580) green: the app opened trx64-mc/registry#11 (`entry-v0.3.1-cores-1`), merged by the registry itself; the entry's url
  is now `https://github.com/Jondalar/TRX64-Ultimate-Kawari/releases/download/v0.3.1/trx64uk.cor` (same SHA-256 93b9c825...). The trigger by
  a published release is not proven yet: v0.3.1 was published before the workflow existed.
- 2026-12-14: rebuilt on `main` with K9's raise to 0.3.2 (one push): `registry.yml` on the published release, pinned to d7420ea1; the tag job
  removed. Lint tree green locally.
- 2026-12-14: new rule (Alex, via MultiCore): "Only releases go into the registry. No pre-release stuff." The registry will refuse a url
  whose release is a pre-release. The call moves out of the tag pipeline into a workflow on this repository's published release
  (`on: release: published`, plus `workflow_dispatch` with a tag), with the publish-entry commit MultiCore sends; its first run re-points
  trx64uk 0.3.1 to the release v0.3.1. Not built yet (Alex's go).
- 2026-12-14: first real run, tag v0.3.1 (run 49393936865): job `registry` green, the app opened trx64-mc/registry#9 (branch
  `entry-uk-v0.3.1-dd512bdd-cores-1`, signed), merged by the registry itself; `cores/trx64uk.toml`: maintained, t50 0.3.1, url the
  pre-release's `trx64uk.cor`, size 3661250, sha256 93b9c825..., idcode 0362c093.
- 2026-12-14: branch run 49390629489 green (the pipeline starts with the job; `registry` skipped, no tag). On `main` by fast-forward (Alex:
  "sonst machen bitte").
- 2026-12-14: branch run 49388642538 ended in `startup_failure`: the selected-actions list did not hold the workflow. MultiCore added it
  (2026-12-14; the other 7 patterns unchanged). The branch moved onto `k9-semver` (both TODO rows), a new run started.
- 2026-12-14: built on `k10-registry`. Local: `tools/check_workflows.py` ok (and its selftest), `ci/lint.sh tree` green. Unproven until the
  first v* tag (no tag is made to test it). A tag's .cor carries x.y.z with or without K9; K9 makes every other build SemVer too.
