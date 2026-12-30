# K9 — SemVer in every trx64uk.cor: x.y.z on its tag, x.y.z-dev+<sha8> on every other build (MultiCore T221's form)

**Status:** ✅ done 2026-12-14 on `main`: main's pre-release `uk-main-dd512bdd` carries `0.3.1-dev+dd512bdd`, the tag v0.3.1's `0.3.1`.
**Repo:** TRX64-Ultimate-Kawari: `software/trx64uk/version.toml` (new), `ci/lib.sh` (`cor_version`, moved from `ci/lane.sh`), `ci/lane.sh`
(steps `package`, `deliver`), `ci/test_version.sh` (new), `ci/lint.sh` (tree), `ci/test_builds.py` (fixtures), `software/trx64uk/README.md`.
**Number:** K9 (registry: the TODO table in `TODO.md`).
**Source (read only):** TRX64U-MultiCore `ci/version.sh` (T221: `X.Y.Z` on a tag, `X.Y.Z-dev+<sha8>` on any other build).

Open (one line, as in the TODO table): none

## 1. Origin

MultiCore, 2026-12-14, for Alex ("We need SemVer .. they must catch up"): every `.cor` carries a SemVer version in its manifest (record 1
`version`) on every build, because the shared registry workflow (trx64-mc/registry, `publish-entry.yml`) turns red on a `.cor` whose version
is not SemVer. Alex, 2026-12-14: build it on a branch; trx64uk works towards 0.3.1.

What the code did before: `ci/lane.sh` `cor_version` gave a v<x.y.z> tag's x.y.z, every other build `<branch>-<sha8>` (`main-f56db917`), the
form of the old Gitea stage `cor`.

## 2. Design

- `software/trx64uk/version.toml` holds `version = "x.y.z"`: the release the tree works towards (now 0.4.1).
- `ci/lib.sh` `cor_version` (sourced by `ci/lane.sh`, testable on its own):
  - a tag (`CI_REF_TYPE`/`GITHUB_REF_TYPE` = tag) gives x.y.z, and the tag must be `v<x.y.z>` of the file: a tag of another number stops the
    build (`raise the file first`), so no release `.cor` carries a number its tree does not say;
  - every other build (main, branches, pull requests) gives `<x.y.z>-dev+<sha8>`, sha8 the first 8 hex digits of the commit;
  - a file that is not x.y.z stops the build.
- `ci/lane.sh`: step `package` passes the version to `pack_cor.sh --version`, step `deliver` writes it into `deliver.json` (and so into the
  pre-release's `manifest.json`); a failing `cor_version` turns the lane red there (`|| die`), no `.cor` with an empty version.
- Unchanged: the pre-release tag (`uk-<branch>-<sha8>`, `uk-v<x.y.z>-<sha8>`; a tag name, not a version), `tools/release_trx64uk.sh` (it
  already refuses a dev build for `--publish`: the version must be a plain x.y.z).
- Release steps: tag `v<x.y.z>` only when `version.toml` says x.y.z; right after the release raise the file to the next number.
- The number follows SemVer (Alex, 2026-12-30: "SemVer bitte ab jetzt"), nobody picks it freely:
  - right after a release: the patch number (0.4.0 -> 0.4.1), so every later build sorts above the release;
  - the first new feature after a release raises the minor number in its own commit (0.4.1 -> 0.5.0); fixes alone leave the patch number;
  - a change that breaks what users have (settings, saves, files) raises the major number, below 1.0.0 the minor number.
- `ci/test_version.sh` (lint tree): main, a branch, a pull request (from `CI_*` and from GitHub's variables) give `<x.y.z>-dev+<sha8>`, the tag
  gives x.y.z, a tag of another number or no version and a file that says `0.3`, `0.03.1`, `v0.3.1` or nothing stop with a line; every result
  matches SemVer 2.0.

## 3. Status and history (newest first)

- 2026-12-30: the number follows SemVer from now on (Alex; §2). `version.toml` 0.4.0 -> 0.4.1 after the release v0.4.0.
- 2026-12-29: `version.toml` 0.3.2 -> 0.4.0 for the release v0.4.0 (Alex); 0.3.2 was never released.
- 2026-12-14: `version.toml` raised to 0.3.2 after the release v0.3.1 (Alex: "0.3.2"); every build of `main` now carries `0.3.2-dev+<sha8>`.
- 2026-12-14: done. Main run 49392276879 green, pre-release `uk-main-dd512bdd` with `0.3.1-dev+dd512bdd`; tag v0.3.1 (run 49393936865) packed
  `0.3.1`, released. Next: raise `version.toml` to the next number (Alex sets it).
- 2026-12-14: branch run 49388749801 (dacf308) green: the core lane packed `trx64uk.cor` with version `0.3.1-dev+dacf3083`, the emulator test
  passed with it, Lint (tree) ran `ci/test_version.sh` green.
- 2026-12-14: branch run 49387682547 red in Lint (tree): `ci/test_version.sh`'s case "the tag from GitHub's variables" gave the dev form, because
  the lint job sets `CI_BRANCH` and `CI_REF_TYPE`, which win over GitHub's; the test now unsets both before its cases.
- 2026-12-14: built on `k9-semver`. Local: `ci/test_version.sh` all passed, `ci/test_builds.py` all passed, `ci/lint.sh tree` green.
