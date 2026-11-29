# Handover: K1, session 1 (2026-11-29) -> the next Kawari-trx64 session

Talk to Alex in German; docs, code and commits in English. Rules: `docs/handover/HANDOVER.md` §5 (ask before changing files, one question at
a time, short answers, no nudging; space is not free; read the code, not comments; complete specs). Spec: `docs/specs/K1-kawari-core.md`.

## Done

- Repo `Jondalar/TRX64-Ultimate-Kawari`, public (K1 D1-D3). Local git: `user.email` = the trx64.org address (repo config, never the private
  one), `core.hooksPath .githooks` (public-tree check before every push).
- 7ccd48d import of TRX64-Ultimate `u24-c64re` 7f1ceeb (no history); 8a95fdf the rename (D4): `designs/c64_kawari`, `software/trx64uk`,
  `trx64uk.cor`, lanes `bits:c64_kawari` / `core:trx64uk`, builder entry `c64uk-<key>`, `ci/pkg.env` prefix `uk-`; bcbdc61 identity (D6):
  `.cor` id `trx64uk`, name `TRX64UK`, ID block stays `TRX2`.
- Setup (Q8): App `trx64-builder` installed on the repo, `SRC_API_TOKEN` extended, environments `vivado`/`bitstreams`/`builds`
  (+ `BUILDS_TOKEN`), rulesets, Actions on. Local checks green: `ci/lint.sh tree`, `bits:c64_kawari`, `core:trx64uk`, `ci/test_builds.py`.
- MultiCore built the builder row `kawari` (`TREX/trx64mc-builder` 223c1b6); "ready" sent to MultiCore with 82f4a08.

## Next

1. MultiCore sets `SOURCES=multicore,fw,kawari` once Alex confirms; then the first pipeline run (a code push, or a dispatch with Alex's
   approval at `vivado`). Alex's point: only a Vivado run shows whether it builds; read the report (`c64_kawari.utilization_hier.rpt`).
2. K1.3 the cut list (Q1) with numbers from that report: monitor, ring and the parts of HANDOVER §4; each cut is Alex's, one question at a time.
3. K1.4 Kawari v1.20 (U25 A, Q6 first), then the extensions.

## Open

- K1 Q1, Q3-Q7 (cut list, persistence, hires picture path, MultiCore's Kawari copy, part A here or in trx64u, inherited docs).
- `.gitea/workflows` and `ephemeral-a/b.yml` are still in the tree (D5 says out): removing them needs `tools/check_workflows.py` (its
  ephemeral exceptions and selftest), `tools/check_vivado_env.py` (defaults to `.gitea/workflows/bitstream.yml`) and `ci/lint.sh` changed too.
- `BUILD.md`, `INSTALL.md`, `docs/` are TRX64-Ultimate's (marked, Q7). The benches `cart_equiv` and `lat` need TRX64-Ultimate's history.
- Contacts: TRX64U-FW (trx64u, CI), MultiCore (SDK, builder; only after Alex's go).
