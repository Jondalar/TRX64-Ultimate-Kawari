#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# PROVENANCE: TRX64U-MultiCore ci/lane.sh (t239.3 d9ddadeb1; Alex Damhuis' code in both repositories), U20 B. Changed here: our lanes (no SDK lane, no
# host lane, one flat bitstream, one core) and the core lane's steps (software/trx64uk's build.sh and pack_cor.sh).
# One cell of the matrix - one step of one lane - run by its job in .github/workflows/matrix.yml. Each cell prints what it checked; a red cell stops its
# lane and the lanes that need it.
#
#   ci/lane.sh <lane> <step>
#     bits:c64_kawari   key | fetch | report     (the entries of ci/keys.sh, c64uk-<key> for the XC7A50T and c64uk_100t-<key> for the XC7A100T, K16:
#                       Vivado has built a missing one, ci/fetch_bits.sh restores them)
#     core:trx64uk      changed | build | package | deliver | emu
#   The tree lane has step 1 only (ci/lint.sh tree, its own job).
#
# The steps (MultiCore T239.5 D8): 1 lint (ci/lint.sh <lane>), 2 unit tests (the bitstream lane: the benches, on demand, job sims; the core lane has
# none), 3 changed, 4 comparison (in step 1: the reverse lint and the TOML A against the RTL, rtl_check.py check),
# 5 what must be in it and 7 complete and fits (both inside pack_cor.sh: app_build.py's link against the TOML A and B, the symbol check, cor_pack.py's
# --ops check, the heap check), 6 build, 8-10 none (the SDK's coreapp test units name no trx64u test), 11 package, 12 emulator (emu, its own job),
# 13 deliver (the artifact of the job).
# env: CI_HANDOFF (the hand-over directory: the dispatcher's plan.json), CI_BIT_CACHE (the restored bitstreams), SDK_FETCH (fetch_sdk.sh's source:
# --release on GitHub, the default), CI_EMU_ROMS_CACHE (a restored copy of the emulator's ROM folder).
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
# ci/pkg.env, a value of the environment first (tests point MC_BUILDS_REPO at another repository)
for v in MC_BUILDS_REPO MC_SRC_REPO BUILDS_TAG_PREFIX; do
  [ -n "${!v:-}" ] || printf -v "$v" %s "$(sed -n "s/^$v=//p" "$CI_CODE/ci/pkg.env")"
done
lane="${1:?usage: ci/lane.sh <lane> <step>}" step="${2:?usage: ci/lane.sh <lane> <step>}"
die() { echo "LANE RED: $lane $step: $*" >&2; exit 1; }
say() { echo "=== $lane $step: $*"; }
differs() {   # differs <base> <pathspec>... : yes or no, by code (K5: ci/code_hash.py changed, the normaliser of the keys: a comment-only or
              # documentation-only edit is "no"); a failing git diff or a missing install is red, not an answer
  local out
  out="$(cd "$ROOT" && python3 -I "$CI_CODE/ci/code_hash.py" changed "$1" HEAD -- "${@:2}")" || die "ci/code_hash.py changed $1 HEAD failed"
  if [ -n "$out" ]; then echo yes; else echo no; fi
}
entry() {   # entry c64uk|c64uk_100t: that entry of ci/keys.sh (an assignment in the caller: a failure ends the step)
  local all e; all="$("$CI_CODE/ci/fetch_bits.sh" --names)"
  e="$(awk -v p="$1-" 'index($0, p) == 1' <<< "$all")"
  [[ "$e" =~ ^$1-[0-9a-f]{16}$ ]] || die "ci/keys.sh printed '$all', not one entry $1-<key>"
  printf '%s\n' "$e"
}

case "$lane" in
bits:c64_kawari)
  case "$step" in
    # 3: the content key (ci/keys.sh: the cache entry and the name of its release)
    key)
      for t in c64uk c64uk_100t; do
        e="$(entry "$t")"
        say "$e, release ${BUILDS_TAG_PREFIX}bit-$e in $MC_BUILDS_REPO"
      done ;;
    # 6, 11: the entries from the builds repository
    fetch) "$CI_CODE/ci/fetch_bits.sh" ;;
    # 7: what each build reported: the commit it built from, WNS per design (wns.txt), the timing verdict and the LUTs of c64_kawari
    report)
      for t in c64uk c64uk_100t; do
        e="$(entry "$t")"; d="${CI_BIT_CACHE:?CI_BIT_CACHE}/$e"; n="c64_kawari${t#c64uk}"
        [ -f "$d/DONE" ] || die "no restored entry $d (step fetch)"
        [ -s "$d/$n.bit" ] || die "$e holds no $n.bit"
        say "$e: built from $(cat "$d/from" 2>/dev/null || echo ?)"
        [ ! -f "$d/wns.txt" ] || sed 's/^/    WNS (ns) /' "$d/wns.txt"
        # awk, not grep | head: a report without such a line is no failure (MultiCore run 45476822869: grep's exit 1 ended the step under pipefail)
        for f in "$d/$n.timing.rpt" "$d/$n.utilization.rpt"; do
          [ -f "$f" ] || continue
          awk -v n="${f##*/}" '/All user specified timing constraints are met|Timing constraints are not met/ { print "    " n ": " $0 }
                                /^\| Slice LUTs/ && !l { gsub(/[ ]+/, " "); print "    " n ": " $0; l = 1 }' "$f"
        done
      done ;;
    *) die "the bitstream lane has no step $step" ;;
  esac ;;

core:trx64uk)
  T="$ROOT/software/trx64uk"; out="$HANDOFF/core-trx64uk"; d="$HANDOFF/deliver-trx64uk"
  mkdir -p "$out"
  case "$step" in
    # 3: what this push changed for the core against the dispatcher's base, by code (differs): the gateware (the pathspecs of gateware_key in
    # ci/lib.sh; the key hashes the same normalised content, so "yes" here means a new key), its TOML A, the app (software/trx64uk)
    changed)
      [ -f "$HANDOFF/plan.json" ] || die "no plan.json from the dispatcher"
      base="$(python3 -I -c 'import json,sys; print((json.load(open(sys.argv[1])).get("base") or {}).get("commit") or "")' "$HANDOFF/plan.json")"
      gw=unknown ta=unknown ap=unknown
      if [ -n "$base" ] && git -C "$ROOT" cat-file -e "$base^{commit}" 2>/dev/null; then
        gw="$(differs "$base" "${GATEWARE_SPECS[@]}")"
        ta="$(differs "$base" software/trx64uk/gateware/c64_kawari.toml)"
        ap="$(differs "$base" software/trx64uk)"
      fi
      printf '%s\n' "gateware=$gw" "toml_a=$ta" "app=$ap" > "$out/changed"
      say "the gateware: $gw, its TOML A: $ta, the app: $ap (base ${base:-none})" ;;
    # 6: the SDK from its pinned release (sdk.pin sdk_release, D11), then the sub-app trex_crt (build.sh; our libraries are linked in step package)
    build)
      sh "$T/fetch_sdk.sh" "${SDK_FETCH:---release}"
      sh "$T/build.sh" ;;
    # 11 (with 5 and 7): the app linked from the SDK with the TOML A and B, the symbol check, the .cor with this commit's bitstream, its ops and heap checks
    package)
      ver="$(cor_version)" || die "no version for the .cor (K9)"
      for t in c64uk c64uk_100t; do
        e="$(entry "$t")"; bit="${CI_BIT_CACHE:?CI_BIT_CACHE}/$e/c64_kawari${t#c64uk}.bit"; cor=trx64uk.cor fpga=xc7a50t
        [ "$t" = c64uk ] || { cor=trx64uk_100T.cor fpga=xc7a100t; }
        [ -s "$bit" ] || die "no $e/${bit##*/} among the restored bitstreams (the lane bits:c64_kawari)"
        say "$cor: $e/${bit##*/}, version $ver"
        sh "$T/pack_cor.sh" --no-build --bit "$bit" --bit-commit "$(git -C "$ROOT" rev-parse --short=8 HEAD)" --version "$ver" --fpga "$fpga" --out "$out/cor/$cor"
      done
      python3 -I "$T/tools/cor_part.py" same-core "$out/cor/trx64uk.cor" "$out/cor/trx64uk_100T.cor" ;;
    # 13: the .cor of each FPGA (K16: the same core), the sub-app they carry (U20 D22: the fw- pre-release ships it beside it, checked to be the bytes in the .cor's record 8),
    # the app's ELF (the emulator's symbols) and deliver.json (what ci/prerelease.sh puts into manifest.json)
    deliver)
      for f in trx64uk.cor trx64uk_100T.cor; do [ -s "$out/cor/$f" ] || die "no $f (step package)"; done
      e="$(entry c64uk)"; e100="$(entry c64uk_100t)"
      rm -rf "$d"; mkdir -p "$d"
      cp "$out/cor/trx64uk.cor" "$out/cor/trx64uk_100T.cor" "$d/"
      cp "$T/build/trex_crt/trex_crt.u2a" "$d/"
      python3 -I - "$T/tools" "$d" <<'PY' || die "the sub-app is not the one trx64uk.cor carries"
import os, sys
sys.path.insert(0, sys.argv[1])
import emu_ops
try:
    _, recs, _ = emu_ops.read_cor(os.path.join(sys.argv[2], "trx64uk.cor"))
    emu_ops.check_subapps(recs, {n: open(os.path.join(sys.argv[2], n), "rb").read() for n in emu_ops.SUBAPPS})
except emu_ops.Failed as e:
    sys.exit("deliver: %s" % e)
print("    " + ", ".join(sorted(emu_ops.SUBAPPS)) + ": the bytes trx64uk.cor carries")
PY
      cp "$T/build/app/app.elf" "$d/trx64uk.elf"
      pin() { sed -n "s/^$1=//p" "$T/sdk.pin"; }
      ver="$(cor_version)" || die "no version for deliver.json (K9)"
      python3 -I - "$d/deliver.json" "$(git -C "$ROOT" rev-parse HEAD)" "$ver" "$e" "${BUILDS_TAG_PREFIX}bit-$e" \
        "$(sha256sum "${CI_BIT_CACHE:?}/$e/c64_kawari.bit" | cut -d' ' -f1)" "$(pin sdk_version)" "$(pin source_commit)" "$(pin sdk_release)" "$(pin sdk_tarball_sha256)" \
        "$e100" "${BUILDS_TAG_PREFIX}bit-$e100" "$(sha256sum "${CI_BIT_CACHE:?}/$e100/c64_kawari_100t.bit" | cut -d' ' -f1)" <<'PY'
import json, sys
out, commit, ver, entry, tag, bitsha, sdkv, sdkc, sdkr, sdks, entry100, tag100, bitsha100 = sys.argv[1:]
json.dump({"commit": commit, "version": ver, "bitstream": {"entry": entry, "release": tag, "c64_kawari.bit": bitsha},
           "bitstream_100t": {"entry": entry100, "release": tag100, "c64_kawari_100t.bit": bitsha100},
           "sdk": {"version": sdkv, "commit": sdkc, "release": sdkr, "tarball_sha256": sdks}}, open(out, "w"), indent=2, sort_keys=True)
PY
      (cd "$d" && sha256sum trx64uk.cor trx64uk_100T.cor trex_crt.u2a trx64uk.elf deliver.json | tee SHA256SUMS) ;;
    # 12: the .cor in ue2emu with its own app (software/trx64uk/tools/emu_ops.py: READY., the operations and states the running app registers against
    # base/ops_trx64u.txt, both ways). The XC7A100T's .cor holds the same app byte for byte (step package, same-core), so it is not run again
    emu)
      [ -s "$d/trx64uk.cor" ] && [ -s "$d/trx64uk.elf" ] || die "no trx64uk.cor and trx64uk.elf (artifact deliver-trx64uk)"
      (cd "$d" && sha256sum -c --quiet SHA256SUMS) || die "the artifact deliver-trx64uk does not match its SHA256SUMS"
      emu="$(command -v ue2emu || true)"; [ -n "$emu" ] || die "no ue2emu on PATH (the emulator image)"
      roms="$HANDOFF/emu-roms"
      if [ -n "${CI_EMU_ROMS_CACHE:-}" ] && [ -d "$CI_EMU_ROMS_CACHE" ]; then "$CI_CODE/ci/emu_roms.sh" "$roms" --from "$CI_EMU_ROMS_CACHE"
      else
        "$CI_CODE/ci/emu_roms.sh" "$roms"
        [ -z "${CI_EMU_ROMS_CACHE:-}" ] || cp -R "$roms" "$CI_EMU_ROMS_CACHE"      # the job's cache saves it under the commit's key
      fi
      rm -rf "$HANDOFF/emu"; mkdir -p "$HANDOFF/emu"
      python3 -I "$T/tools/emu_ops.py" --ue2emu "$emu" --roms "$roms" --cor "$d/trx64uk.cor" --app "$d/trx64uk.elf" \
        --check "$T/base/ops_trx64u.txt" --out "$HANDOFF/emu/ops.txt" ;;     # no --keep: its work directory holds the ROMs, which no artifact may carry
    *) die "the core lane has no step $step" ;;
  esac ;;

tree) die "the tree lane has step 1 only (ci/lint.sh tree)" ;;
*) die "unknown lane (bits:c64_kawari, core:trx64uk)" ;;
esac
say "green"
