# K12 — A fork's pull request builds no gateware: one path for every bitstream (port of TRX64-Ultimate U43)

**Status:** 🔨 built 2026-12-16 on `main` (87928f3): TRX64-Ultimate's U43 taken 1:1 (S1, S2); push run 49905704728 green (S3); open: the
first fork pull request (S4).
**Repo:** TRX64-Ultimate-Kawari: `.github/workflows/matrix.yml`, `.github/workflows/pipeline.yml` (comment), `ci/order.py`,
`ci/test_builds.py`, `CONTRIBUTING.md`, this spec, K2 D4, K5 §5, `TODO.md`.
**Number:** K12 (registry: the TODO table in `TODO.md`).
**Source (read only):** TRX64-Ultimate (GitHub) PR #46, branch `u43-fork-prs-one-path`, commit b0d6704; its spec
`docs/specs/U43-fork-prs-one-path.md` there. Sent by TRX64U-FW on 2026-12-16 with Alex's instruction.

Open (one line, as in the TODO table): first fork PR (S4)

## 1. Origin

TRX64-Ultimate's contributor PR #45 (issue #43, the REU's double start under turbo; K13 here) was the first fork pull request there since
U31. Its run took the builder's path for outside commits (U27 D4, our K2 D4) and failed twice on two gaps in the builder (K5 §5): first
the key run, then the build. Each attempt needed Alex's click at `vivado`, and it built on the builder, not on Hetzner.

Alex, 2026-12-16 (to TRX64U-FW): if he has to merge the pull request anyway, there should be no extra hurdles and no second procedure.
"Umbauen und Kawari anweisen das auch so zu machen." Here (Alex, 2026-12-16): "Ja klar".

## 2. Decisions

- **D1: a fork's pull request builds no gateware anywhere.** GitHub gives a `pull_request` run from a fork no secret, so it cannot start
  the Hetzner server (`HCLOUD_TOKEN`), and no fork code runs on the builder either. The dispatcher's host for such a run is `none`.
- **D2: what its run does.** Lint and the benches on GitHub's runners (as before). When the commit's bitstream entry is released already
  (a change that leaves the gateware as it is), the bitstream job fetches it through `bitstreams-hetzner` (no gate, no secret) and the core
  and emulator lanes run. When the entry is missing, the bitstream, core and emulator jobs do not run and the summary says why. No
  approval at `vivado`: there is nothing to approve.
- **D3: the maintainer's step, the only one.** Read the change. Then push its head commit, unchanged and with the contributor as author,
  to a branch of this repository:
  ```
  git fetch origin pull/<n>/head
  git push origin <sha>:refs/heads/contrib/pr-<n>-<sha8>
  ```
  That push is an ordinary run (`pipeline.yml` runs on every branch but `scratch/**`; Alex's account: no click; `VIVADO_HOST` decides
  where Vivado runs, Hetzner today). Its checks belong to the same commit, so the pull request shows them. Merge the pull request itself;
  then delete the `contrib/` branch. A new head commit of the pull request gets a new branch (its own `<sha8>`; no force push).
- **D4: the builder keeps its path for outside commits** (MultiCore's rows use it); this repository no longer sends it a fork's work
  order. Its two gaps are fixed there anyway (K5 §5), so a `VIVADO_HOST=builder` push of ours keys and builds.
- Supersedes K2 D4.

## 3. Design (as TRX64-Ultimate's U43, our names)

- `matrix.yml`, step "Where Vivado runs": `VIVADO_HOST` gives `builder` or `hetzner`; a `pull_request` event (pipeline.yml runs the
  matrix for a fork's pull request only: its `matrix` job's `if`) sets `none` and says so in the summary.
- `ci/order.py`: `ORDER_HOST=none` is allowed; the builder's work order is empty, the outputs still name the missing entries.
- Job `approve`: not for `vivado_host` `none`.
- Job `bits`: runs for `none` only when nothing is missing; its environment is `bitstreams` for the builder, else `bitstreams-hetzner`
  (it exists here, without rules). `core` needs `bits`, `emu` needs `core`: both follow it. The keeper (`pipeline.yml` `vivado_server`)
  skipped fork runs already.
- The work-order summary for `none` with a missing entry: "No Vivado in a fork's pull request ...".
- `CONTRIBUTING.md`: what a contributor's run does; and its old sentence about an `integration` branch, which this repository does not
  have (pull requests go to `main`).

## 4. Checks

- **S1:** `ci/test_builds.py` green with the new case "order: none -> the builder's order is empty" (empty order, outputs `missing=true`
  and the entry). Done 2026-12-16 on this Mac.
- **S2:** `matrix.yml` and `pipeline.yml` parse (PyYAML); `ci/lint.sh tree` green. Done 2026-12-16.
- **S3:** the push run of this commit: host `hetzner`, unchanged behaviour for a push. Done: run 49905704728 (head 208478f) green, Vivado
  on Hetzner, no click.
- **S4:** the first fork pull request: host `none`, no `approve`, lint and benches green; `bits`, `core`, `emu` as D2. Open.

## 5. Open

- S4.

## 6. Status and history

- 2026-12-16: TRX64U-FW sent U43 (PR #46, b0d6704) with Alex's instruction; Alex here: "Ja klar". Taken 1:1 with our names (K2, K12),
  S1 and S2 on this Mac; pushed together with K13.
- 2026-12-16: run 49905704728 (87928f3 + 208478f) green: S3.
