#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Stage `sims`: the benches listed in ci/sims.txt, in trx64-sim-env.
#
#   ci/sims.sh [-t TIER] [-f] [-j CORES] [name ...]  TIER 1 (default) or 2; 2 runs both
#   ci/sims.sh --check-deps name ...         run the benches in a copy that holds only
#                                            the files ci/sims.deps (or the record) declares for them
#   ci/sims.sh [-t TIER] [-j CORES] [name ...] --limit   print the minutes the benches that would run may take altogether, run nothing
#   ci/sims.sh --key name ...                print the key of each bench and what it is made of; runs nothing
#   ci/sims.sh --record [--record-seconds N] name ...   run each bench in a clean copy of the tracked files with ci/simreads.c
#                                            preloaded and write the files it read into ci/sims.reads (Linux only)
#   ci/sims.sh -t TIER --shards N            print how the GitHub matrix spreads the benches
#                                            of TIER over runners (K7, TRX64-Ultimate U34; runs nothing)
#
# K3: MultiCore's ci/sims.sh (origin/main 07729bd58: T174 D5 records, the core budget of ci/sims.threads) with TRX64-Ultimate's rules
# (the long benches alone, the timeouts in percent). Not taken from MultiCore: its plan, lanes, experimental cores and red marks.
#
# The benches that have to run share a budget of CORES (-j; CI_SIMS_CORES; else CI_SIMS_JOBS from the runner's config envs, but never
# more than half the cpus the job can see). Every bench costs the threads it runs at once (ci/sims.threads, default 1); the next bench
# starts when its cost fits into what is left, the longest first. A bench whose listed timeout is SOLO_TIMEOUT or more runs after the
# others, alone. A bench passes when its command exits 0, its output has a PASS (or PASSED) line and no FAIL, FAILED or TIMEOUT line,
# and it ends within its timeout (ci/sims.txt's, times CI_SIMS_TMO_PCT / 100). A failing bench does not stop the others: the summary
# at the end lists all of them, and the stage fails if one did, unless ci/sims.red lists it as known red (Alex, 2026-12-03): then its
# verdict is reported under KNOWN RED and the stage goes on. A bench without a result fails the stage even when listed there.
#
# Per-bench cache (T31): a bench has a key over the content (ci/lib.sh files_key: comments and documentation left out) of exactly the
# files ci/sims.deps lists for it (no line there: the whole tree) or its record, its name and command in ci/sims.txt (not its
# timeout), the simulator versions and KEY_EPOCH. A PASS leaves a marker $CI_SIMS_OK/bench/<name>.<key>; a bench whose key has a
# marker is not run again ("cached PASS"). -f ignores the markers. Only a PASS writes one, and only when everything the bench was
# seen reading is covered by its deps or its record.
#
# T174 D5 (MultiCore): a bench whose line in ci/sims.deps is `@reads` has a RECORD in ci/sims.reads: the files its process tree opened
# (ci/simreads.c, LD_PRELOAD), the paths it looked for and did not find, the directories it listed. Its key is the content of exactly
# those files (plus whether the looked-for paths exist and the names in the listed directories). A bench without a record gets one
# from its first PASS under the preload: the runner's copy ($CI_SIMS_OK/reads/<bench>), and the marker goes under the key of that
# record ("record taken"). A run that reads more than the record extends the runner's copy and the marker goes under the key of the
# extended record; a run whose log is empty (the preload did not work) is not cached. No record: the declared specs, or the whole tree.
#
# ROMs (U20 A6): the bench ROMs are not tracked. Before a bench runs, the pins of
# ci/roms.txt it names are fetched into the tree (ci/roms.py, size and SHA-256
# checked; store ROMS_STORE, else /cache/roms). A source that cannot be reached
# makes the bench SKIPPED (not red, no marker); a wrong hash makes it FAIL.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# This script was once part of every bench's key, so a comment here threw away all
# 40 PASS markers and the stage then ran every bench (run 1113, 2026-10-31; 40 of
# them do not fit in the stage's 120 minutes). The key carries this number instead:
# raise it by one when a change here can change a verdict - the verdict rules, the
# timeout handling, what a bench is given to read, the command it is run with. A
# comment, a message or a helper that cannot change an outcome leaves it alone.
# 2 (K3): the key hashes normalised content and records (every bench runs once).
KEY_EPOCH=2

tier=1 force="" check="" jobs="" keyonly="" record="" record_secs="" limitonly="" shards=""
while [ $# -gt 0 ]; do
  case "$1" in
    -t) tier="$2"; shift 2 ;;
    -f) force=1; shift ;;
    -j) jobs="$2"; shift 2 ;;
    --check-deps) check=1; force=1; shift ;;
    --key) keyonly=1; force=1; shift ;;
    --record) record=1; force=1; shift ;;
    --limit) limitonly=1; shift ;;
    --record-seconds) record_secs="$2"; shift 2 ;;
    --shards) shards="$2"; shift 2 ;;
    *) break ;;
  esac
done
# cpus: what this job can use - nproc, cut to the cgroup quota (a container with --cpus=3 still sees all of nproc's cores)
cpus="$(nproc 2>/dev/null || echo 1)"
if read -r quota period 2>/dev/null < /sys/fs/cgroup/cpu.max && [ "$quota" != max ] && [ "${period:-0}" -gt 0 ]; then
  q=$(( (quota + period - 1) / period )); [ "$q" -ge 1 ] && [ "$q" -lt "$cpus" ] && cpus="$q"
fi
# the budget: -j wins, then CI_SIMS_CORES; the runner's CI_SIMS_JOBS is capped to half of the cpus
if [ -z "$jobs" ]; then
  half=$(( (cpus + 1) / 2 ))
  jobs="${CI_SIMS_CORES:-}"
  if [ -z "$jobs" ]; then
    jobs="${CI_SIMS_JOBS:-$half}"
    [ "$jobs" -le "$half" ] || jobs="$half"
  fi
fi
[ "$jobs" -ge 1 ] 2>/dev/null || jobs=1
# A bench whose timeout is this long gets the machine to itself (Alex, 2026-11-01:
# "Die Langlaeufer nur alleine und nicht parallel"). turbo measured it: 2043 s alone,
# and a timeout after 2400 s with three others beside it. The long ones run after the
# others, one at a time, longest first.
SOLO_TIMEOUT=2400
# --shards N (K7: TRX64-Ultimate's U34, docs/specs/K7-sims-split.md): the runners of the GitHub matrix's sims job, one line each: its name,
# then its benches. A long bench (the solo lane above) gets a runner of its own, named after it; the others go into N groups (group1 ..
# groupN), the longest timeout first into the group whose timeouts add up to the least. No keys, no simulator: the dispatcher calls it.
if [ -n "$shards" ]; then
  case "$shards" in *[!0-9]*|0*) echo "--shards $shards is no count" >&2; exit 2 ;; esac
  awk -F'|' -v tier="$tier" -v solo="$SOLO_TIMEOUT" '
    $1 == "" || $1 ~ /^#/ { next }
    $1 + 0 > tier + 0 { next }
    { print $3 + 0, $2, ($3 + 0 >= solo + 0 ? "solo" : "group") }' "$ROOT/ci/sims.txt" | sort -k1,1nr -k2,2 | awk -v n="$shards" '
    $3 == "solo" { print $2, $2; next }
    { b = 1; for (i = 2; i <= n; i++) if (load[i] < load[b]) b = i; load[b] += $1; g[b] = g[b] " " $2 }
    END { for (i = 1; i <= n; i++) if (g[i] != "") print "group" i g[i] }'
  exit 0
fi
# CI_SIMS_TMO_PCT: every timeout of ci/sims.txt in percent on this runner (default 100), the solo lane still chosen by the listed
# value. GitHub's hosted runner (4 vCPU, its speed varies by a third: TRX64-Ultimate's scaler alone 1368 s, then 1825 s) takes 150,
# matrix.yml.
TMO_PCT="${CI_SIMS_TMO_PCT:-100}"
case "$TMO_PCT" in ''|*[!0-9]*) echo "CI_SIMS_TMO_PCT=$TMO_PCT is no percentage" >&2; exit 2 ;; esac
want=" $* "
[ -z "$check$keyonly$record" ] || [ "$want" != "  " ] || { echo "--check-deps, --key and --record need bench names" >&2; exit 2; }
ok_dir="${CI_SIMS_OK:-/cache/sims-ok}/bench"
logdir="${CI_SIM_LOGS:-$ROOT/.ci/sims}"
mkdir -p "$logdir"
cd "$ROOT"
cache_on=""
if mkdir -p "$ok_dir" 2>/dev/null && [ -w "$ok_dir" ]; then cache_on=1; fi
# T174 D5: the runner's copy of the records (a run that read more than ci/sims.reads says extends it) and the preload that logs the reads
reads_cache="$(dirname "$ok_dir")/reads"
simreads() { python3 "$ROOT/ci/simreads.py" "$@"; }
shim="" shimdir=""
if [ -z "$keyonly$limitonly" ]; then
  shimdir="$(mktemp -d)"; trap 'rm -rf "$shimdir"' EXIT
  if gcc -shared -fPIC -O1 -o "$shimdir/simreads.so" "$ROOT/ci/simreads.c" -ldl 2>"$shimdir/gcc.log"; then
    shim="$shimdir/simreads.so"
  else
    echo "ci/simreads.c did not build ($(head -1 "$shimdir/gcc.log")): benches with a record keep the whole-tree key" >&2
  fi
else
  shim=key-only     # the key is the same with or without the preload; only a run needs it
fi
versions="trx64-sim-env:4 epoch $KEY_EPOCH $(tool_versions)"

# deps_of <bench>: the specs of its line in ci/sims.deps, macros replaced, on one line.
# Exit 3: no line for it; 1: the file is wrong (a macro that is not defined).
deps_of() {
  awk -v want="$1" '
    function resolve(tok,   n, i, parts, out) {
      if (tok !~ /^@/ || tok == "@reads") return tok
      if (!(tok in text)) { bad = 1; return "" }
      n = split(text[tok], parts, /[ \t]+/); out = ""
      for (i = 1; i <= n; i++) if (parts[i] != "") out = out " " resolve(parts[i])
      return out
    }
    /^[ \t]*(#|$)/ { next }
    /^[ \t]/ { if (cur != "") text[cur] = text[cur] " " $0; next }
    {
      key = $1
      if (key ~ /^@/) { i = index($0, "="); } else { sub(/:$/, "", key); i = index($0, ":"); }
      text[key] = substr($0, i + 1); cur = key
    }
    END {
      if (!(want in text)) exit 3
      n = split(text[want], parts, /[ \t]+/); out = ""
      for (i = 1; i <= n; i++) if (parts[i] != "") out = out " " resolve(parts[i])
      if (bad) exit 1
      print out
    }' "$ROOT/ci/sims.deps" 2>/dev/null
}

# declare_specs <bench>: the kind of its key (recorded | declared | tree), then the pathspecs it is made of, one per line.
declare_specs() {
  local s rc f
  # T174 D5 (automatic): a bench with a stored record - committed, or the one an earlier run of this runner wrote - is keyed by it
  if [ -n "$shim" ] && f="$(simreads specs "$1" --cache "$reads_cache" 2>/dev/null)" && [ -n "$f" ]; then
    printf 'recorded\n'; printf '%s\n' "$f"; return 0
  fi
  s="$(deps_of "$1")"; rc=$?
  if [ $rc -eq 0 ] && [ -n "$s" ]; then
    case " $s " in
      *" @reads "*)
        # recorded (T174 D5): its files are the record's; without the preload to verify them, or without a record, the whole tree
        if [ -n "$shim" ] && f="$(simreads specs "$1" --cache "$reads_cache")" && [ -n "$f" ]; then
          printf 'recorded\n'; printf '%s\n' "$f"; return 0
        fi
        echo "$1: \`@reads\` without a usable record or preload: whole tree" >&2 ;;
      *) printf 'declared\n'; printf '%s\n' $s; return 0 ;;
    esac
  else
    [ $rc -eq 3 ] || echo "ci/sims.deps is wrong for $1: whole tree" >&2
  fi
  printf 'tree\n'; printf '%s\n' designs cores vendor tools ci
}

# bench_key <bench> <command>: key and kind (recorded | declared | tree) of the bench.
bench_key() {
  local name="$1" cmd="$2" kind k specs=() extra=""
  { read -r kind; while IFS= read -r k; do specs+=("$k"); done; } < <(declare_specs "$name")
  k="$(files_key "${specs[@]}")" || {
    echo "key of $name: a declared path is missing, whole tree instead" >&2
    kind=tree
    k="$(files_key designs cores vendor tools ci)"
  }
  if [ "$kind" = recorded ]; then
    extra="$(simreads extra "$name" --cache "$reads_cache" | sha256sum | cut -c1-16)"
    k="$k+$extra"
  fi
  printf '%s %s\n' "$(printf '%s\n%s\n%s\n%s\n' "$k" "$name" "$cmd" "$versions" | sha256sum | cut -c1-16)" "$kind"
}

# verdict_of <log> <rc> <tmo>
verdict_of() {
  if [ "$2" -eq 124 ]; then echo "TIMEOUT after ${3}s"
  elif [ "$2" -ne 0 ]; then echo "FAIL (exit $2)"
  elif grep -qE 'FAIL|TIMEOUT' "$1"; then echo "FAIL (output)"
  elif ! grep -qE '(^|[^A-Za-z])PASS(ED)?([^A-Za-z]|$)' "$1"; then echo "FAIL (no PASS line)"
  else echo PASS
  fi
}

# sandbox <bench> [all]: a directory with the files the bench declares and nothing else (all: every tracked file, for --record).
sandbox() {
  local dir kind specs=() k
  dir="$(mktemp -d)"
  if [ "${2:-}" = all ]; then specs=(.)
  else
    { read -r kind; while IFS= read -r k; do specs+=("$k"); done; } < <(declare_specs "$1")
    case "$kind" in declared|recorded) ;; *) echo "$1 has no declaration to check" >&2; return 1 ;; esac
  fi
  git -C "$ROOT" ls-files -s -z -- "${specs[@]}" | python3 -c '
import os, shutil, sys
root, dst = sys.argv[1:3]
for ent in sys.stdin.buffer.read().split(b"\0"):
    if not ent: continue
    meta, path = ent.split(b"\t", 1)
    path = path.decode()
    src, to = os.path.join(root, path), os.path.join(dst, path)
    os.makedirs(os.path.dirname(to), exist_ok=True)
    if meta.split()[0] == b"160000":      # a submodule: the checkout itself, linked
        os.symlink(src, to)
    else:
        shutil.copy2(src, to, follow_symlinks=False)
' "$ROOT" "$dir" || return 1
  printf '%s\n' "$dir"
}

# threads_of <bench>: what it costs against the core budget (ci/sims.threads, "name: n"; no line = 1)
threads_of() {
  local n
  n="$(awk -F: -v want="$1" '/^[ \t]*(#|$)/ { next } { k = $1; gsub(/[ \t]/, "", k); if (k == want) { v = $2; gsub(/[ \t]/, "", v); print v; exit } }' "$ROOT/ci/sims.threads" 2>/dev/null)"
  case "$n" in ''|*[!0-9]*|0) echo 1 ;; *) echo "$n" ;; esac
}

# plan: what to run, with the keys
names=() tmos=() cmds=() tiers=() keys=() kinds=() cached=()
n_run=0
while IFS='|' read -r t name tmo cmd; do
  case "$t" in ''|'#'*) continue ;; esac
  if [ -z "$check$keyonly$record" ]; then [ "$t" -le "$tier" ] || continue; fi
  [ "$want" = "  " ] || [[ "$want" == *" $name "* ]] || continue
  read -r key kind < <(bench_key "$name" "$cmd")
  names+=("$name"); tmos+=("$tmo"); cmds+=("$cmd"); tiers+=("$t"); keys+=("$key"); kinds+=("$kind")
  if [ -z "$force" ] && [ -n "$cache_on" ] && [ -f "$ok_dir/$name.$key" ]; then
    cached+=(1)
  else
    cached+=(""); n_run=$((n_run + 1))
  fi
done < "$ROOT/ci/sims.txt"
[ ${#names[@]} -gt 0 ] || { echo "no bench selected"; exit 1; }

# --limit (MultiCore T174 D5.3): the wall time the benches that would run may take, from their own timeouts (times CI_SIMS_TMO_PCT) and
# their threads against the core budget: the parallel ones one after the other on the budget (sum of timeout x threads / budget) plus
# the longest of them (a list schedule is never later), then each long one alone, plus 5 minutes. Cached benches cost nothing.
if [ -n "$limitonly" ]; then
  tot=0 longest=0 solo_secs=0
  for i in "${!names[@]}"; do
    [ -z "${cached[$i]}" ] || continue
    s=$(( tmos[i] * TMO_PCT / 100 ))
    if [ "${tmos[$i]}" -ge "$SOLO_TIMEOUT" ]; then solo_secs=$(( solo_secs + s )); continue; fi
    w="$(threads_of "${names[$i]}")"; [ "$w" -le "$jobs" ] || w="$jobs"
    tot=$(( tot + s * w )); [ "$s" -le "$longest" ] || longest="$s"
  done
  secs=$(( (tot + jobs - 1) / jobs + longest + solo_secs + 300 ))
  echo $(( (secs + 59) / 60 ))
  exit 0
fi

# --key: what each key is made of, nothing runs
if [ -n "$keyonly" ]; then
  for i in "${!names[@]}"; do
    nf="$({ read -r _; cat; } < <(declare_specs "${names[$i]}") | wc -l | tr -d ' ')"
    printf 'KEY %s %s %s files=%s%s\n' "${names[$i]}" "${keys[$i]}" "${kinds[$i]}" "$nf" "$([ -z "${cached[$i]}" ] || echo ' (a PASS marker exists)')"
  done
  exit 0
fi

# --record: each bench in a clean copy of the tracked files (no build output to skip a read), the preload on, the reads into ci/sims.reads.
# --record-seconds N stops a long bench after N seconds: what it read until then is the record, the first full run extends the runner's copy.
if [ -n "$record" ]; then
  [ -n "$shim" ] || { echo "--record needs ci/simreads.c built (gcc)" >&2; exit 2; }
  rc_all=0
  for i in "${!names[@]}"; do
    name="${names[$i]}"; secs="${record_secs:-$(( tmos[i] * TMO_PCT / 100 ))}"
    sb="$(sandbox "$name" all)" || { rc_all=1; continue; }
    rlog="$logdir/$name.rec.log"; rdeps="$logdir/$name.rec.deps"; rm -f "$rdeps"
    start=$(date +%s)
    (cd "$sb" && PYTHONDONTWRITEBYTECODE=1 PYTHONPYCACHEPREFIX="$sb/.pyc" LD_PRELOAD="$shim" SIM_READS_ROOT="$sb" SIM_DEPS_LOG="$rdeps" \
      timeout "$secs" bash -c "set -o pipefail; ${cmds[$i]}") > "$rlog" 2>&1 < /dev/null
    rc=$?
    rm -rf "$sb"
    verdict="$(verdict_of "$rlog" "$rc" "$secs")"
    if [ "$verdict" != PASS ] && ! { [ -n "$record_secs" ] && [ "$rc" -eq 124 ]; }; then
      echo "RECORD $name: $verdict, no record written (log $rlog)"; rc_all=1; continue
    fi
    if [ ! -s "$rdeps" ]; then echo "RECORD $name: the preload logged nothing, no record written"; rc_all=1; continue; fi
    simreads normalize "$rdeps" | simreads put "$name"
    printf 'RECORD %s: %s in %ds, %s lines (%s files)\n' "$name" "$verdict" $(( $(date +%s) - start )) \
      "$(simreads lines "$name" | wc -l | tr -d ' ')" "$(simreads specs "$name" | wc -l | tr -d ' ')"
  done
  exit $rc_all
fi

[ "$n_run" -eq 0 ] || heavy_lock

# roms_gate <bench> <dir>: the pinned upstream ROMs the bench reads (ci/roms.txt, U20 D14) are made to exist under <dir>.
# Sets rom_verdict: empty = go on; "SKIPPED (no ROM: <path>)" = a source could not be reached (not red, not cached);
# "FAIL (ROM: <path>)" = size or SHA-256 wrong. MultiCore's form (T239.1 D12, S16).
roms_gate() {
  local out rc
  rom_verdict=""
  [ -n "$(python3 -I "$ROOT/ci/roms.py" need "$1")" ] || return 0
  out="$(python3 -I "$ROOT/ci/roms.py" fetch --root "$2" --bench "$1" --strict 2>&1)"; rc=$?
  printf '%s\n' "$out" >> "$logdir/$1.out"
  case $rc in
    0) ;;
    3) rom_verdict="SKIPPED (no ROM: $(printf '%s\n' "$out" | sed -n 's/^roms: MISSING \([^ ]*\) .*/\1/p' | head -1))" ;;
    *) rom_verdict="FAIL (ROM: $(printf '%s\n' "$out" | sed -n 's/^roms: BAD \([^ ]*\) .*/\1/p' | head -1))" ;;
  esac
}

# run_one <bench>: in a worker. What the stage prints for the bench goes to
# $logdir/<bench>.out, the verdict to <bench>.result (verdict|seconds|kind|note).
run_one() {
  local name="$1" tmo cmd key kind verdict note="" rc start secs sb specs k missing log auto
  # shellcheck disable=SC1090
  source "$logdir/$name.job"
  tmo=$(( tmo * TMO_PCT / 100 ))
  start=$(date +%s)
  log="$logdir/$name.log"
  rm -f "$logdir/$name.deps" "$logdir/$name.out"
  if [ -n "$check" ]; then
    if ! sb="$(sandbox "$name")"; then echo "no sandbox for $name" > "$logdir/$name.out"; echo "no sandbox||$kind|" > "$logdir/$name.result"; return 0; fi
    roms_gate "$name" "$sb"
    if [ -n "$rom_verdict" ]; then rm -rf "$sb"; printf '%s|0|%s|\n' "$rom_verdict" "$kind" > "$logdir/$name.result"; printf -- '--- done %s: %s\n' "$name" "$rom_verdict"; return 0; fi
    (cd "$sb" && timeout "$tmo" bash -c "set -o pipefail; $cmd") > "$log" 2>&1 < /dev/null
    rc=$?
    rm -rf "$sb"
  elif roms_gate "$name" "$ROOT"; [ -n "$rom_verdict" ]; then
    printf '%s|0|%s|\n' "$rom_verdict" "$kind" > "$logdir/$name.result"; printf -- '--- done %s: %s\n' "$name" "$rom_verdict"; return 0
  elif [ "$kind" = recorded ] || { [ -n "$shim" ] && [ "$shim" != key-only ]; }; then
    # T174 D5: every bench runs under the preload (a bench without a record gets one from this run). The preload logs every file the
    # process tree opens; python reads its sources (no stale .pyc stands in for them)
    PYTHONDONTWRITEBYTECODE=1 PYTHONPYCACHEPREFIX="$logdir/$name.pyc" LD_PRELOAD="$shim" SIM_READS_ROOT="$ROOT" SIM_DEPS_LOG="$logdir/$name.deps" \
      timeout "$tmo" bash -c "set -o pipefail; $cmd" > "$log" 2>&1 < /dev/null
    rc=$?
    rm -rf "$logdir/$name.pyc"
  else
    SIM_DEPS_LOG="$logdir/$name.deps" timeout "$tmo" bash -c "set -o pipefail; $cmd" > "$log" 2>&1 < /dev/null
    rc=$?
  fi
  secs=$(( $(date +%s) - start ))
  verdict="$(verdict_of "$log" "$rc" "$tmo")"
  auto=""
  if [ "$verdict" = PASS ] && [ -z "$check" ] && [ "$kind" != recorded ] && [ -n "$shim" ] && [ "$shim" != key-only ]; then
    # no record yet: this run's reads become the runner's record, and the PASS goes under the key of that record (only when the preload logged)
    simreads normalize "$logdir/$name.deps" > "$logdir/$name.reads" 2>/dev/null || : > "$logdir/$name.reads"
    if [ -s "$logdir/$name.reads" ] && [ -n "$cache_on" ] && simreads cache "$name" --cache "$reads_cache" < "$logdir/$name.reads"; then
      read -r key kind < <(bench_key "$name" "$cmd"); auto=1; note=" (record taken)"
    fi
  fi
  if [ -z "$auto" ] && [ "$verdict" = PASS ] && [ -z "$check" ] && [ "$kind" = declared ] && [ -s "$logdir/$name.deps" ]; then
    # the files the bench says it read, against what its deps cover
    specs=()
    { read -r _; while IFS= read -r k; do specs+=("$k"); done; } < <(declare_specs "$name")
    git -C "$ROOT" ls-files -- "${specs[@]}" | sort -u > "$logdir/$name.covered"
    missing="$(sort -u "$logdir/$name.deps" | grep -vxFf "$logdir/$name.covered" || true)"
    if [ -n "$missing" ]; then
      { echo "DEPS INCOMPLETE: $name read, and ci/sims.deps does not list:"; printf '  %s\n' $missing; } >> "$logdir/$name.out"
      note=" (deps incomplete, not cached)"
      kind=incomplete
    fi
  fi
  if [ "$verdict" = PASS ] && [ -z "$check" ] && [ "$kind" = recorded ]; then
    # T174 D5: what the run really read, against the record. Empty: the preload did not log (never cache what was not watched). More: the
    # runner's copy of the record grows and the marker goes under the key of the grown record, which is the content the run saw.
    simreads normalize "$logdir/$name.deps" > "$logdir/$name.reads" 2>/dev/null || : > "$logdir/$name.reads"
    if [ ! -s "$logdir/$name.reads" ]; then
      echo "NO READS LOGGED: $name; not cached" >> "$logdir/$name.out"
      note=" (no reads logged, not cached)"; kind=incomplete
    else
      missing="$(simreads missing "$name" "$logdir/$name.deps" --cache "$reads_cache")"
      if [ -n "$missing" ]; then
        { echo "RECORD EXTENDED: $name read, and ci/sims.reads does not hold ($(echo "$missing" | wc -l | tr -d ' ') lines):"; printf '  %s\n' $missing | head -40; } >> "$logdir/$name.out"
        if [ -n "$cache_on" ] && simreads cache "$name" --cache "$reads_cache" < "$logdir/$name.reads"; then
          read -r key _ < <(bench_key "$name" "$cmd")
          note=" (record extended)"
        else
          note=" (record extended, cache not writable, not cached)"; kind=incomplete
        fi
      fi
    fi
  fi
  if [ "$verdict" != PASS ]; then
    tail -25 "$log" >> "$logdir/$name.out"
  elif [ -z "$check" ] && [ -n "$cache_on" ] && [ "$kind" != incomplete ]; then
    printf '%s %s\n' "$(git -C "$ROOT" rev-parse --short=8 HEAD)" "$(date -u +%FT%TZ)" > "$ok_dir/$name.$key"
    # shellcheck disable=SC2012
    ls -1t "$ok_dir/$name".* | tail -n +4 | xargs rm -f
  fi
  printf '%s|%s|%s|%s\n' "$verdict$note" "$secs" "$kind" "$note" > "$logdir/$name.result"
  printf -- '--- done %s: %s, %ds\n' "$name" "$verdict$note" "$secs"
}

para=() solo=()
for i in "${!names[@]}"; do
  [ -z "${cached[$i]}" ] || continue
  name="${names[$i]}"
  printf 'tmo=%q cmd=%q key=%q kind=%q\n' "${tmos[$i]}" "${cmds[$i]}" "${keys[$i]}" "${kinds[$i]}" > "$logdir/$name.job"
  if [ "${tmos[$i]}" -ge "$SOLO_TIMEOUT" ]; then solo+=("${tmos[$i]} $name"); else para+=("${tmos[$i]} $name"); fi
done
if [ $((${#para[@]} + ${#solo[@]})) -gt 0 ]; then
  echo "=== $((${#para[@]} + ${#solo[@]})) of ${#names[@]} benches to run: ${#para[@]} on a budget of $jobs cores on $cpus cpus (threads per bench: ci/sims.threads), ${#solo[@]} alone; timeouts at ${TMO_PCT}%"
fi
if [ ${#para[@]} -gt 0 ]; then
  # the longest first; a bench starts when its threads fit into the free part of the budget (a bench wider than the budget runs alone)
  pids=() pid_w=() used=0
  reap() {
    local k alive=() alive_w=()
    for k in "${!pids[@]}"; do
      if kill -0 "${pids[$k]}" 2>/dev/null; then alive+=("${pids[$k]}"); alive_w+=("${pid_w[$k]}")
      else wait "${pids[$k]}" 2>/dev/null; used=$((used - pid_w[k])); fi
    done
    pids=("${alive[@]}"); pid_w=("${alive_w[@]}")
  }
  while read -r tmo name; do
    w="$(threads_of "$name")"
    while :; do
      reap
      [ "$used" -eq 0 ] && break
      [ $((used + w)) -le "$jobs" ] && break
      sleep 2
    done
    echo "--- start $name (timeout $(( tmo * TMO_PCT / 100 ))s, $w threads, $((used + w)) of $jobs)"
    run_one "$name" &
    pids+=("$!"); pid_w+=("$w"); used=$((used + w))
  done < <(printf '%s\n' "${para[@]}" | sort -rn)
  wait
fi
if [ ${#solo[@]} -gt 0 ]; then
  echo "=== the long benches, one at a time (timeout >= ${SOLO_TIMEOUT}s)"
  while read -r tmo name; do
    echo "--- start $name (timeout $(( tmo * TMO_PCT / 100 ))s, alone)"
    run_one "$name"
  done < <(printf '%s\n' "${solo[@]}" | sort -rn)
fi

# the known red benches (ci/sims.red): their failure is reported, not fatal
red_known=" $(awk -F'|' '!/^[ \t]*(#|$)/ { print $1 }' "$ROOT/ci/sims.red" 2>/dev/null | tr '\n' ' ') "
failed=()
soft=()
summary=()
for i in "${!names[@]}"; do
  name="${names[$i]}"
  if [ -n "${cached[$i]}" ]; then
    echo "=== $name (tier ${tiers[$i]}): cached PASS ${keys[$i]} ($(cat "$ok_dir/$name.${keys[$i]}"))"
    summary+=("$(printf '%-16s %-22s %4ds  %s' "$name" "cached PASS" 0 "${keys[$i]} ${kinds[$i]}")")
    continue
  fi
  echo "=== $name (tier ${tiers[$i]}) key ${keys[$i]} ${kinds[$i]}"
  [ ! -f "$logdir/$name.out" ] || cat "$logdir/$name.out"
  if [ ! -f "$logdir/$name.result" ]; then
    failed+=("$name"); summary+=("$(printf '%-16s %-22s' "$name" "no result")"); continue
  fi
  IFS='|' read -r verdict secs _ < "$logdir/$name.result"
  note=""
  case "$verdict" in
    PASS*) [[ "$red_known" != *" $name "* ]] || note="  (listed in ci/sims.red, passed: take it off)" ;;
    SKIPPED*) note="  (no ROM source reached: not red, not cached)" ;;
    *) if [[ "$red_known" == *" $name "* ]]; then soft+=("$name"); note="  known red (ci/sims.red): reported, not fatal"
       else failed+=("$name"); fi ;;
  esac
  summary+=("$(printf '%-16s %-22s %4ss%s' "$name" "$verdict" "$secs" "$note")")
done

echo
echo "=== summary (tier $tier)"
printf '%s\n' "${summary[@]}"
if [ ${#soft[@]} -gt 0 ]; then echo "KNOWN RED (ci/sims.red, reported, not fatal): ${soft[*]}"; fi
if [ ${#failed[@]} -gt 0 ]; then echo "FAILED: ${failed[*]}"; exit 1; fi
echo "=== sims done in $(lap)"
