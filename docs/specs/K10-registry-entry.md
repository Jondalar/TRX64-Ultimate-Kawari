# K10 — A v* tag hands trx64uk's pre-release to the core registry (trx64-mc/registry, MultiCore T239.4.5 D13)

**Status:** 🔨 the tag job worked once (v0.3.1, registry PR #9 merged by itself); to be rebuilt: Alex's rule "only releases go into the registry" (§3).
**Repo:** TRX64-Ultimate-Kawari: `.github/workflows/pipeline.yml` (job `registry`, output `tag` of job `prerelease`), `ci/prerelease.sh` (the
output), `ci/lint.sh` (workflow check: only a local `uses:` must be a file).
**Number:** K10 (registry: the TODO table in `TODO.md`).
**Source (read only):** trx64-mc/registry `.github/workflows/publish-entry.yml` at 5663938db2bca7f919bdd478a17dfcc7d7abed52 (its PR #6); the job as
MultiCore sent it, 2026-12-14.

Open (one line, as in the TODO table): rebuild on the published release (new publish-entry pin), re-point 0.3.1

## 1. Origin

MultiCore T239.4.5, 2026-12-14. Alex first approved a registry step of this repository's own (entry generator, signing, pull request; built,
tested and dropped unpushed when the plan changed); then (Alex, via MultiCore: "if that makes more sense! stop the others") the registry got
one reusable publish workflow for every repository, and each repository only calls it after its release. trx64uk's state: maintained (Alex).

## 2. Design

- Job `registry` of `pipeline.yml`, after `prerelease`, only on a v* tag (`startsWith(github.ref, 'refs/tags/v')`, the pre-release green): it
  calls `publish-entry.yml` pinned to its commit with `release` = the pre-release's tag (`uk-v<x.y.z>-<sha8>`), `release-repository`
  Jondalar/trx64mc-builds, `project` this repository, `maintainer` Jondalar, `maintained` trx64uk, `app-id` the variable REGISTRY_APP_ID; the
  secrets REGISTRY_APP_KEY and REGISTRY_SSH_KEY by name (`secrets: inherit` does not reach a workflow of another owner). The workflow reads
  `trx64uk.cor` and SHA256SUMS of that pre-release; the .cor's version must be SemVer (K9).
- `ci/prerelease.sh` writes `tag=<tag>` to `GITHUB_OUTPUT`; the job `prerelease` declares it as its output `tag`.
- The Result needs `registry` too: a red registry run turns the run red; skipped (every push that is no v* tag) does not.
- `ci/lint.sh` tree, check "workflow": a job-level `uses:` must exist as a file only when it is local (`./`); a workflow of another repository
  is checked by `tools/check_workflows.py` rule 4 (pinned by a full commit SHA).
- The repository allows only listed actions: Alex adds
  `trx64-mc/registry/.github/workflows/publish-entry.yml@5663938db2bca7f919bdd478a17dfcc7d7abed52` (Settings, Actions, General). Without it
  GitHub refuses every run of `pipeline.yml` at startup (`startup_failure`), not only a tag's: the called workflow is resolved before any `if:`.
  A new pin of the workflow needs its new entry in that list first.

## 3. Status and history (newest first)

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
