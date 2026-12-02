#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# K3 (MultiCore T215's test, files_key part): a failing stage inside files_key must fail the key (non-zero, a message, no key on stdout).
# Runs ci/lib.sh in a scratch repo whose ci/code_hash.py is a fake that fails the stage named in FAKE_FAIL. bash ignores set -e inside a
# subshell on the left of `||`, so each stage needs its own check. tree_key (the gateware key) hashes raw bytes here and calls no code_hash.py.
set -u
src="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
mkdir -p "$T/ci" "$T/a"
cp "$src/ci/lib.sh" "$T/ci/lib.sh"
cat > "$T/ci/code_hash.py" <<'PY'
import os, sys
c = sys.argv[1]
if os.environ.get("FAKE_FAIL") == c:
    sys.exit(1)
if c == "keep":
    sys.stdout.write(sys.stdin.read())
elif c == "hash-paths":
    [print("0" * 40) for _ in sys.stdin.read().split("\n") if _]
PY
echo x > "$T/a/f"
git -C "$T" init -q && git -C "$T" add a ci && git -C "$T" -c user.email=a@b -c user.name=t commit -qm t
fails=0
t() {   # t <name> <expect: ok|fail> <FAKE_FAIL> <function...>
  local name="$1" want="$2" ff="$3"; shift 3
  local out err rc
  out="$(FAKE_FAIL="$ff" bash -c 'source "$1/ci/lib.sh"; shift; "$@"' _ "$T" "$@" 2>"$T/err")"; rc=$?
  err="$(cat "$T/err")"
  if [ "$want" = ok ]; then [ "$rc" = 0 ] && [ -n "$out" ] && { echo "ok   $name"; return; }
  else [ "$rc" != 0 ] && [ -z "$out" ] && [ -n "$err" ] && { echo "ok   $name (rc=$rc, no key, message: $(echo "$err" | tail -1))"; return; }; fi
  echo "FAIL $name rc=$rc out='$out'"; fails=$((fails + 1))
}
t "files_key all stages fine gives a key" ok none files_key a/f
t "files_key: code_hash check fails -> no key" fail check files_key a/f
t "files_key: keep fails -> no key" fail keep files_key a/f
t "files_key: hash-paths fails -> no key" fail hash-paths files_key a/f
t "tree_key needs no code_hash.py" ok check tree_key a
echo "$fails failed"; [ "$fails" = 0 ]
