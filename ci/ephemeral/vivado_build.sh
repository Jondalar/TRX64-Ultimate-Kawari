#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# PROVENANCE: TRX64-Ultimate ci/ephemeral/vivado_build.sh (branch u27-hetzner, 45ee98e; Alex Damhuis' code in both repositories), K2. Changed
# here: our entry c64uk-<key>; the parity build takes the files of the builder's release from its SHA256SUMS (our release has c64_kawari.bit
# only).
#
# K2: the Vivado build of job hz_vivado (.github/workflows/matrix.yml) on the repository's Hetzner server (ci/ephemeral/user-data-runner.sh), the
# same build the builder runs for this repository's row: `ci/bitstream.sh c64u` (every designs/*/build.tcl for the XC7A50T: designs/c64_kawari),
# and `ci/bitstream.sh c64u_100t` for the XC7A100T (K16), one after the other on the one server,
# in the image vivado-env:2024.1, with the build options of the tree's ci/vivado.env exported, into an empty bitstream cache, so the cache entry
# c64uk-<key> it leaves is the one the builder would publish. The entry's name (ci/keys.sh) is made in the same image, with the code-hash
# libraries of ci/ephemeral/codehash.sh (K5).
#
#   ci/ephemeral/vivado_build.sh OUT_DIR [ENTRY...]
#       this checkout, the entries named (default: every one of ci/keys.sh), the XC7A50T's first; a failed build does not stop the next one and
#       makes the exit code 1 at the end (K16); OUT_DIR/<entry>/ gets the entry (bitstreams, key, from, wns.txt, reports, *.vivado.log.gz, *.steps.txt), the job's
#       summary its WNS and Vivado's time
#   ci/ephemeral/vivado_build.sh --parity SHA ENTRY OUT_DIR
#       the environment check: the tree of commit SHA of this repository (fetched by its hash into a repository of its own) is built the same way;
#       its entry must be ENTRY, a key the builder has published. The builder's release <prefix>bit-ENTRY is downloaded (the builds repository
#       is public): its SHA256SUMS, then every file it lists (key, from, wns.txt, reports.tar.gz, the bitstreams), each checked against it;
#       ci/ephemeral/vivado_parity.py compares WNS, utilization and the configuration data; its table goes to the job's summary, its verdict is
#       the exit code. Nothing is published (the builder's release of that key exists).
#
# The image is the one /etc/gh-ephemeral-image names (the snapshot's record, its ID checked); TRX_CACHE is the server's Vivado cache
# (EPH_VIVADO_CACHE, default /var/lib/gh-vivado/cache: the snapshot's IP and out-of-context entries, TRX64-Ultimate's, and every one a build here
# added); TRX_VIVADO_THREADS the builder's 8 (EPH_VIVADO_THREADS sets another; the log of the builder's release uk-bit-c64uk-3f0f53ad0077c6ea:
# "Multithreading enabled for place_design using a maximum of 8 CPUs"); on a CCX23 Vivado still uses at most its 4 cores (TRX64-Ultimate's
# log: "maximum of 4 CPUs", fw-bit-c64u-3db636b51bf15e4f; its U27 8939062). The result does not depend on it: K2's parity build of e719ae8
# here equals the builder's (run 46717961939); the setting is the builder's. ci/bitstream.sh fails on negative WNS, as on the builder.
#
# Live log: the container runs in the background, ci/ephemeral/vivado_follow.py beside it reads every designs/<design>/build/vivado.log as
# Vivado writes it and prints its progress lines (steps, phases, timing summaries, overlaps, ERROR, CRITICAL WARNING) at once; it ends with the
# container (15 s at most after it).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
die() { echo "vivado_build.sh: $*" >&2; exit 1; }
ENTRY_RE='^c64uk(_100t)?-[0-9a-f]{16}$'

parity="" want=""
if [ "${1:-}" = --parity ]; then
  [ $# -eq 4 ] || die "usage: vivado_build.sh --parity SHA ENTRY OUT_DIR"
  parity=$2 want=$3
  shift 3
  [[ "$parity" =~ ^[0-9a-f]{40}$ ]] || die "--parity wants a full commit hash, not '$parity'"
  [[ "$want" =~ ^c64uk-[0-9a-f]{16}$ ]] || die "--parity wants an entry c64uk-<key>, not '$want'"
fi
if [ $# -lt 1 ] || { [ -n "$parity" ] && [ $# -ne 1 ]; }; then die "usage: vivado_build.sh OUT_DIR [ENTRY...] | --parity SHA ENTRY OUT_DIR"; fi
out=$1
shift

rec=/etc/gh-ephemeral-image
[ -r "$rec" ] || die "no $rec: this server was not made from the Vivado snapshot"
image=$(awk '$1 == "image_ref" { print $2 }' "$rec")
id_want=$(awk '$1 == "image_id" { print $2 }' "$rec")
id_got=$(docker image inspect --format '{{.Id}}' "$image")
[ "$id_got" = "$id_want" ] || die "image $image is $id_got, the snapshot's record says $id_want"
cache=${EPH_VIVADO_CACHE:-/var/lib/gh-vivado/cache}
[ -d "$cache" ] && [ -w "$cache" ] || die "no writable Vivado cache $cache"
# K5: the keys (ci/keys.sh below, ci/bitstream.sh in the build) are made in the image, with the code-hash libraries of the pipeline's build
# image mounted (ci/ephemeral/codehash.sh): the image has none of its own, and the server's Python is not the image's
ch_dir=$(mktemp -d "${RUNNER_TEMP:-/tmp}/codehash.XXXXXX")
trap 'rm -rf "$ch_dir"' EXIT
"$HERE/codehash.sh" "$ch_dir" "$image"
ch=(-v "$ch_dir:/opt/codehash" -e CODE_HASH_LIBS=/opt/codehash -e TREE_SITTER_LANGUAGE_PACK_CACHE_DIR=/opt/codehash/grammars)

# entries TREE: the entries of TREE's ci/keys.sh, one per line
entries() {
  local e all
  all=$(docker run --rm --user "$(id -u):$(id -g)" -v "$1:/w" -w /w "${ch[@]}" "$image" ci/keys.sh)
  [ -n "$all" ] || die "ci/keys.sh printed no entry"
  while IFS= read -r e; do [[ "$e" =~ $ENTRY_RE ]] || die "ci/keys.sh printed '$e', not an entry c64uk-<key> or c64uk_100t-<key>"; done <<< "$all"
  printf '%s\n' "$all"
}

# build TREE DEST ENTRY: ci/bitstream.sh c64u (c64u_100t for an entry c64uk_100t-<key>) of TREE (a git checkout), the entry into DEST/<entry> and its seconds into DEST/<entry>.seconds;
# prints the entry's name on stdout, everything else on stderr (the step log)
build() {
  local tree=$1 dest=$2 entry=$3 board=c64u bdir=build line n=0 opts=() logs=() w dpid fpid rc=0 t t0 t1 d threads=${EPH_VIVADO_THREADS:-8}
  case "$entry" in c64uk_100t-*) board=c64u_100t bdir=build_100t ;; esac
  # the build options of the tree's ci/vivado.env, taken as ci/keys.sh takes them (TRX_*, T79_*, T16_* with a plain value only)
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    [[ "$line" =~ ^[[:space:]]*(#.*)?$ ]] && continue
    [[ "$line" =~ ^((TRX|T79|T16)_[A-Z0-9_]+)=([A-Za-z0-9_.,:+-]*)$ ]] || die "ci/vivado.env line $n is not a build option"
    opts+=(-e "${BASH_REMATCH[1]}=${BASH_REMATCH[3]}")
  done < "$tree/ci/vivado.env"
  w=$(mktemp -d "${RUNNER_TEMP:-/tmp}/hz.XXXXXX")
  mkdir -p "$w/bit" "$w/handoff"
  rm -rf "${tree:?}"/designs/*/"${bdir:?}"
  for t in "$tree"/designs/*/build.tcl; do logs+=("$(dirname "$t")/$bdir/vivado.log"); done
  echo "=== $entry: Vivado in $image, $threads threads on $(nproc) cores, TRX_CACHE $cache ($(find "$cache" -mindepth 1 -maxdepth 1 | wc -l) entries)" >&2
  t0=$(date -u +%s)
  docker run --rm --user "$(id -u):$(id -g)" -v "$tree:/w" -v "$cache:/trx-cache" -v "$w:/hz" -w /w ${opts[@]+"${opts[@]}"} "${ch[@]}" \
    -e TRX_VIVADO_THREADS="$threads" -e TRX_CACHE=/trx-cache -e CI_BIT_CACHE=/hz/bit -e CI_HANDOFF=/hz/handoff -e CI_RUN_ID=hz \
    "$image" ci/bitstream.sh "$board" >&2 &
  dpid=$!
  python3 -I "$HERE/vivado_follow.py" --pid "$dpid" "${logs[@]}" >&2 &
  fpid=$!
  wait "$dpid" || rc=$?
  # the follower reads what is left and ends by itself: 15 s at most
  for _ in $(seq 30); do kill -0 "$fpid" 2> /dev/null || break; sleep 0.5; done
  kill "$fpid" 2> /dev/null || true
  wait "$fpid" 2> /dev/null || true
  t1=$(date -u +%s)
  [ "$rc" = 0 ] || die "ci/bitstream.sh $board of $entry failed (exit $rc) after $(((t1 - t0) / 60)) min $(((t1 - t0) % 60)) s"
  d="$w/bit/$entry"
  [ -f "$d/DONE" ] || die "ci/bitstream.sh left no entry $entry (its key differs from ci/keys.sh's?): $(ls "$w/bit")"
  mkdir -p "$dest"
  rm -rf "${dest:?}/$entry"
  cp -R "$d" "$dest/$entry"
  rm -rf "$w"
  echo "$((t1 - t0))" > "$dest/$entry.seconds"
  echo "$entry"
}

if [ -z "$parity" ]; then
  all=$(entries "$ROOT")
  sel=("$@")
  [ ${#sel[@]} -gt 0 ] || mapfile -t sel <<< "$all"
  for e in "${sel[@]}"; do grep -qxF -- "$e" <<< "$all" || die "$e is no entry of this tree (ci/keys.sh: $(tr '\n' ' ' <<< "$all"))"; done
  bad=()
  mkdir -p "$out"
  while IFS= read -r e; do          # in the order of ci/keys.sh: the XC7A50T's first
    [[ " ${sel[*]} " == *" $e "* ]] || continue
    # its own shell with -e: `||` would switch it off inside the function; the exit code is read after it
    set +e
    (set -e; build "$ROOT" "$out" "$e" > /dev/null < /dev/null)
    rc=$?
    set -e
    if [ "$rc" != 0 ]; then
      bad+=("$e")
      echo "### Vivado on Hetzner: $e FAILED (the step log and the artifact hetzner-vivado-failed)" >> "${GITHUB_STEP_SUMMARY:-/dev/stdout}"
      continue
    fi
    s=$(cat "$out/$e.seconds")
    rm -f "${out:?}/${e:?}.seconds"
    {
      echo "### Vivado on Hetzner: $e"
      echo
      echo "Built from \`$(cat "$out/$e/from")\` in $((s / 60)) min $((s % 60)) s (${EPH_VIVADO_THREADS:-8} threads on $(nproc) cores)."
      echo
      echo '```'
      cat "$out/$e/wns.txt"
      echo '```'
    } >> "${GITHUB_STEP_SUMMARY:-/dev/stdout}"
    ls -l "$out/$e"
  done <<< "$all"
  [ ${#bad[@]} -eq 0 ] || die "failed: ${bad[*]}"
  exit 0
fi

# ---- --parity: the tree of SHA, built and compared with the builder's release
# shellcheck disable=SC1091
. "$ROOT/ci/pkg.env"
src=$(mktemp -d "${RUNNER_TEMP:-/tmp}/parity.XXXXXX")
# a repository of its own (ci/bitstream.sh asks git inside the container, which sees only the mounted tree: a worktree's .git points outside)
git init --quiet "$src/tree"
git -C "$src/tree" fetch --quiet --no-tags --depth 1 "$(git -C "$ROOT" remote get-url origin)" "$parity"
git -C "$src/tree" -c advice.detachedHead=false checkout --quiet --detach "$parity"
entry=$(entries "$src/tree" | grep "^c64uk-")
[ "$entry" = "$want" ] || die "commit $parity is entry $entry, not $want"
build "$src/tree" "$out" "$entry" > /dev/null
s=$(cat "$out/$entry.seconds")
rm -f "$out/$entry.seconds"
b="$src/builder"
mkdir -p "$b"
base="https://github.com/$MC_BUILDS_REPO/releases/download/${BUILDS_TAG_PREFIX}bit-$entry"
curl -fsSL --retry 3 -o "$b/SHA256SUMS" "$base/SHA256SUMS" || die "the builder's release ${BUILDS_TAG_PREFIX}bit-$entry has no SHA256SUMS"
files=$(awk '$2 ~ /^(key|from|wns\.txt|reports\.tar\.gz|[a-z0-9_]+\.bit)$/ { print $2 }' "$b/SHA256SUMS")
case " $(echo "$files" | tr '\n' ' ')" in *" key "*" wns.txt "*) ;; *) die "the builder's SHA256SUMS lists no key and wns.txt: $(echo "$files" | tr '\n' ' ')" ;; esac
for f in $files; do
  curl -fsSL --retry 3 -o "$b/$f" "$base/$f" || die "the builder's release ${BUILDS_TAG_PREFIX}bit-$entry has no $f"
done
(cd "$b" && awk '$2 ~ /^(key|from|wns\.txt|reports\.tar\.gz|[a-z0-9_]+\.bit)$/' SHA256SUMS | sha256sum --check --strict --quiet -) \
  || die "the builder's release does not match its SHA256SUMS"
[ ! -f "$b/reports.tar.gz" ] || tar -xzf "$b/reports.tar.gz" -C "$b"
rc=0
python3 -I "$HERE/vivado_parity.py" "$out/$entry" "$b" > "$src/parity.md" || rc=$?
{
  echo "### Vivado on Hetzner: parity build of \`$parity\` ($entry)"
  echo
  echo "Built in $((s / 60)) min $((s % 60)) s, ${EPH_VIVADO_THREADS:-8} threads on $(nproc) cores, nothing published (the builder's release exists)."
  echo
  cat "$src/parity.md"
} | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
rm -rf "$src"
exit "$rc"
