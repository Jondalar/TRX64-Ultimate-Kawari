#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# PROVENANCE: TRX64-Ultimate ci/ephemeral/test_dryrun.sh (branch u27-hetzner, 45ee98e; Alex Damhuis' code in both repositories), K2. Changed
# here: TRX64-Ultimate's F-a/F-b parts (JIT runner, proof.sh, snapshot.sh, the sweep by age) are left out with their scripts; new are the
# checks that only this repository's servers are touched (the Hetzner project is shared with TRX64-Ultimate), with their negative controls;
# our design c64_kawari in the live log and the parity checks.
#
# K2 (docs/specs/K2-vivado-hetzner-switch.md): the Vivado host's scripts with --dry-run (hcloud.sh, ghrunner.sh, apptoken.sh) or --fake
# (vivado_server.py: a simulated Hetzner project, GitHub repository and clock) and fake tokens; no request leaves the machine.
#  - hz_start's path for a new server: the snapshot (the newest), the registration token, the user data, create (the first available pair, the
#    labels, no SSH key, IPv4 only), wait; the failed job's delete of its server and runner;
#  - the user data passes bash -n, has no @FIELD@ left, fits the API's 32 KiB and holds the token, the label, the repository and the cap;
#  - refusals: create without purpose=gh-ephemeral, without repo, without an image, a label value with "/"; nothing sent without a token;
#  - this repository's servers only: hcloud.sh delete leaves another repository's server alone and refuses a selector without this
#    repository's term; vivado_server.py lists, takes, keeps, adopts, sweeps and attaches only servers whose repo label is its repository;
#  - TRX64-Ultimate's U27 checks: the deadline arithmetic (minute 55, 115, 175, ...), lease and reuse, no take within 3 minutes before a minute
#    55 or while its keeper decides, none of a closing server or an offline runner; the keeper deletes an idle server at minute 55 and keeps a
#    busy one until 115, leaves a server a newer run leased, hands over to a newer run of its ref, adopts a server whose holder is over, backs
#    off when a run takes the server during its close; the sweep; attach refuses a runner with a label more; the label rule (matrix.yml's
#    hz_vivado, the runner's user data, runner-data's refusals, the job-started hook); the registration token and the App token only in their
#    file, outputs and mask lines; no package upgrades on the server; the live Vivado log; the parity verdict.
# Every check of a script or a workflow has a negative control: the same check run on a copy with one planted fault, which must fail.
#
#   ci/ephemeral/test_dryrun.sh          exit 0 when every check passed (needs bash, curl, jq, openssl, python3 with PyYAML)
set -euo pipefail
E="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WFD="$(cd "$E/../../.github/workflows" && pwd)"
W=$(mktemp -d "${TMPDIR:-/tmp}/eph-test.XXXXXX")
trap 'rm -rf "$W"' EXIT
export HCLOUD_TOKEN=fake-hcloud-token-0123456789 RUNNER_ADMIN_TOKEN=ghs_fake_app_installation_0123456789 GH_READ_TOKEN=ghs_fake_read_0123456789
unset GITHUB_ACTIONS GITHUB_OUTPUT GITHUB_STEP_SUMMARY
ROOTPW=FAKE-ROOT-PASSWORD-dry-run
REGTOK=AFAKEREGTOKENDRYRUNONLY0123456
LOG=$W/all.log
OUT=$W/outputs
: > "$OUT"   # a failed first step must not end the test: every check reports
fails=0

result() { if [ "$1" = 0 ]; then echo "ok   $2"; else echo "FAIL $2"; fails=$((fails + 1)); fi; }
check() { local name=$1 rc=0; shift; "$@" || rc=$?; result "$rc" "$name"; }
# a step of the path: its output into the log (and into its own file), its exit code a check
step() {
  local name=$1 rc=0; shift
  "$@" > "$W/step.log" 2>&1 || rc=$?
  cat "$W/step.log" >> "$LOG"
  result "$rc" "step: $name"
}
out_is() { [ "$(awk -F= -v k="$1" '$1 == k { v = substr($0, length(k) + 2) } END { print v }' "$OUT")" = "$2" ]; }
not_in() { ! grep -F -q -- "$1" "$2"; }
only_masked() { awk -v s="$1" 'index($0, s) && index($0, "::add-mask::") != 1 { bad = 1 } END { exit bad }' "$2"; }
has() { grep -F -q -- "$1" "$2"; }

# ---- hz_start's path for a new server (matrix.yml), then the failed job's delete
step "image: the newest Vivado snapshot" "$E/hcloud.sh" --dry-run image --selector purpose=gh-ephemeral,role=vivado --outputs "$OUT"
check "image: 300002 (2 days old) before 300001 (30 days)" out_is image_id 300002
step "registration token" "$E/ghrunner.sh" --dry-run reg-token --repo Example/dry-run --out "$W/reg" --outputs "$OUT"
step "user data" "$E/ghrunner.sh" runner-data --reg-file "$W/reg" --repo Example/dry-run --name gh-vr-1-1 --label viv-0123456789abcdef01234567 \
  --cap-minutes 360 --out "$W/user-data" --outputs "$OUT"
step "create" "$E/hcloud.sh" --dry-run create --name gh-vr-1-1 --label purpose=gh-ephemeral --label role=vivado-runner \
  --label repo=Example.dry-run --label lease=1-1 --label rname=gh-vr-1-1 --label rlabel=viv-0123456789abcdef01234567 \
  --user-data "$W/user-data" --types "ccx23 ccx33" --locations "nbg1 fsn1" --image 300002 --outputs "$OUT"
check "create: ccx23 in fsn1 (nbg1 unavailable), EUR 0.1378" bash -c "$(declare -f out_is); OUT='$OUT'; out_is server_type ccx23 && out_is location fsn1 &&
  out_is price_hourly 0.1378"
check "create: the body named the labels and the snapshot, IPv4 only, no SSH key, the user data not shown" bash -c "
  grep -F -q '\"repo\": \"Example.dry-run\"' '$W/step.log' && grep -F -q '\"image\": \"300002\"' '$W/step.log' &&
  grep -F -q '\"enable_ipv6\": false' '$W/step.log' && ! grep -F -q 'ssh_keys' '$W/step.log' &&
  grep -F -q 'bytes of cloud-init user data, not shown' '$W/step.log'"
sid=$(awk -F= '$1 == "server_id" { print $2 }' "$OUT")
step "wait for the server" "$E/hcloud.sh" --dry-run wait --id "$sid" --outputs "$OUT"
check "outputs: server_id, the create and running times" bash -c "$(declare -f out_is); OUT='$OUT'; out_is server_id 100100 &&
  [ -n \"\$(awk -F= '\$1 == \"t_create\"' '$OUT')\" ] && [ -n \"\$(awk -F= '\$1 == \"t_running\"' '$OUT')\" ]"
step "the failed job: delete its server" "$E/hcloud.sh" --dry-run delete --repo Example/dry-run --id "$sid"
check "the failed job: server 100100 deleted" has "server 100100 (gh-vr-dry-run): deleted" "$W/step.log"
step "the failed job: delete its runner by name" "$E/ghrunner.sh" --dry-run delete --repo Example/dry-run --name gh-vr-1-1
step "list" "$E/hcloud.sh" --dry-run list

# ---- the user data
check "user data: bash -n" bash -n "$W/user-data"
check "user data: no @FIELD@ left" awk '/@[A-Z_]+@/ { bad = 1 } END { exit bad }' "$W/user-data"
check "user data: at most 32 KiB" test "$(wc -c < "$W/user-data" | tr -d ' ')" -le 32768
check "user data: holds the registration token, the label, the repository and the cap" bash -c "grep -F -q \"REG='$REGTOK'\" '$W/user-data' &&
  grep -F -q 'RUNNER_LABEL=viv-0123456789abcdef01234567' '$W/user-data' && grep -F -q 'REPO=Example/dry-run' '$W/user-data' &&
  grep -F -q 'CAP_MINUTES=360' '$W/user-data'"
check "registration token file: mode 600" bash -c "[ \"\$(ls -l '$W/reg' | cut -c1-10)\" = '-rw-------' ]"

# ---- refusals
check "create refuses a label value with /" bash -c "! '$E/hcloud.sh' --dry-run create --name a --label purpose=gh-ephemeral --label repo=a/b --image 1 --user-data '$W/user-data' > '$W/r1' 2>&1"
check "create refuses a server without purpose=gh-ephemeral" bash -c "! '$E/hcloud.sh' --dry-run create --name a --label repo=a.b --image 1 --user-data '$W/user-data' > '$W/r2' 2>&1"
check "create refuses a server without its repository" bash -c "! '$E/hcloud.sh' --dry-run create --name a --label purpose=gh-ephemeral --image 1 --user-data '$W/user-data' > '$W/r3' 2>&1"
check "create refuses a server without the snapshot" bash -c "! '$E/hcloud.sh' --dry-run create --name a --label purpose=gh-ephemeral --label repo=a.b --user-data '$W/user-data' > '$W/r4' 2>&1"
check "without a token nothing is sent" bash -c "env -u HCLOUD_TOKEN '$E/hcloud.sh' list > '$W/r5' 2>&1; [ \$? = 1 ] && grep -F -q 'HCLOUD_TOKEN is not set' '$W/r5'"
check "image refuses a selector without purpose=gh-ephemeral" bash -c "! '$E/hcloud.sh' --dry-run image --selector role=vivado > '$W/r6' 2>&1"
cat "$W"/r? >> "$LOG"

# ---- this repository's servers only: hcloud.sh (the canned servers: 100001 and 100002 of Example/dry-run, 100003 of Example/other)
t_hc_foreign() {
  local o=$U/hcf.log
  ! "$1/hcloud.sh" --dry-run delete --repo Example/dry-run --id 100003 > "$o" 2>&1 &&
  grep -F -q "not a server of Example.dry-run: left alone" "$o" && ! grep -F -q "DELETE https://api.hetzner.cloud/v1/servers/100003" "$o" &&
  ! "$1/hcloud.sh" --dry-run delete --id 100001 > /dev/null 2>&1
}
t_hc_selector() {
  local o=$U/hcs.log
  ! "$1/hcloud.sh" --dry-run delete --repo Example/dry-run --selector "purpose=gh-ephemeral,role=vivado-runner" > "$o" 2>&1 &&
  ! grep -F -q "DELETE https" "$o" &&
  ! "$1/hcloud.sh" --dry-run delete --repo Example/dry-run --selector "purpose=gh-ephemeral,repo=Example.other" > "$o" 2>&1 &&
  ! grep -F -q "DELETE https" "$o" &&
  "$1/hcloud.sh" --dry-run delete --repo Example/dry-run --selector "purpose=gh-ephemeral,repo=Example.dry-run,lease in (999-1,999-2)" > "$o" 2>&1 &&
  grep -F -q "selector [purpose=gh-ephemeral,repo=Example.dry-run,lease in (999-1,999-2)]: 1 server(s)" "$o" &&
  grep -F -q "server 100002 (gh-vr-999-1): deleted" "$o" && grep -F -q "primary IP 200002 (192.0.2.2): deleted" "$o" &&
  ! grep -F -q "DELETE https://api.hetzner.cloud/v1/servers/100003" "$o"
}

# ---- the repository's Vivado server (vivado_server.py --fake: a simulated Hetzner project, GitHub repository and clock)
U=$W/k2
mkdir -p "$U"
# the worlds: one JSON file per scenario, the clock at NOW, server 11 made C seconds before (age 20 min unless the scenario says otherwise)
cat > "$U/mkworld.py" <<'PY'
import json, sys
NOW = 1800000000
REPO = "Example.repo"


def srv(sid=11, age=20, lease="200-1", leased_ago=None, state=None, status="running", rid=7, name="gh-vr-100-1", label="viv-aaa", repo=REPO):
    c = NOW - age * 60
    lab = {"purpose": "gh-ephemeral", "role": "vivado-runner", "repo": repo, "lease": lease, "leased": str(c if leased_ago is None else NOW - leased_ago * 60),
           "rname": name, "rlabel": label, "rid": str(rid)}
    if state:
        lab["state"] = state
    return {"id": sid, "name": name, "status": status, "created": c, "labels": lab, "location": {"name": "nbg1"},
            "server_type": {"name": "ccx23", "prices": [{"location": "nbg1", "price_hourly": {"net": "0.1378"}}]},
            "public_net": {"ipv4": {"id": 900 + sid}, "ipv6": None}}


def runner(rid=7, name="gh-vr-100-1", status="online", busy=False, labels=("viv-aaa",)):
    return {"id": rid, "name": name, "status": status, "busy": busy, "labels": list(labels)}


def run(rid, status="in_progress", event="push", branch="x", jobs=()):
    return {"id": rid, "status": status, "event": event, "head_branch": branch, "head_repository": {"full_name": "Example/repo"}, "jobs": list(jobs)}


START = {"name": "matrix / Vivado on Hetzner: server (reuse or start)", "status": "completed", "conclusion": "success", "labels": ["ubuntu-latest"]}
RESULT_DONE = {"name": "Result", "status": "completed", "conclusion": "success", "labels": ["ubuntu-latest"]}
RESULT_LIVE = {"name": "Result", "status": "queued", "labels": ["ubuntu-latest"]}
C = NOW - 20 * 60
own = run(200, jobs=[START, RESULT_DONE])
# a server of another repository in the same Hetzner project (TRX64-Ultimate's): idle, its holder over; its runner is not this repository's
other = srv(sid=21, lease="100-1", rid=27, name="gh-vr-900-1", label="viv-zzz", repo="Example.other")
W = {
    "reuse": {"servers": [srv(lease="100-1")], "runners": [runner()], "runs": [run(100, "completed")]},
    "age53": {"servers": [srv(age=53, lease="100-1")], "runners": [runner()], "runs": [run(100, "completed")]},
    "age56": {"servers": [srv(age=56, lease="100-1")], "runners": [runner()], "runs": [run(100, "completed")]},
    "age58": {"servers": [srv(age=58, lease="100-1")], "runners": [runner()], "runs": [run(100, "completed")]},
    "closing": {"servers": [srv(lease="100-1", state="closing")], "runners": [runner()], "runs": [run(100, "completed")]},
    "offline": {"servers": [srv(lease="100-1")], "runners": [runner(status="offline")], "runs": [run(100, "completed")]},
    "keep55": {"servers": [srv()], "runners": [runner()], "runs": [own]},
    "keep115": {"servers": [srv()], "runners": [runner(busy=True)], "runs": [own], "events": [{"at": C + 70 * 60, "runner": {"id": 7, "busy": False}}]},
    "newerlease": {"servers": [srv()], "runners": [runner()],
                   "runs": [own, run(300, branch="y", jobs=[{"name": "matrix / Vivado on Hetzner: build (ci/bitstream.sh c64u)", "status": "queued", "labels": ["viv-aaa"]}])],
                   "events": [{"at": C + 30 * 60, "server_labels": {"id": 11, "set": {"lease": "300-1", "leased": str(C + 30 * 60)}}},
                              {"at": C + 50 * 60, "job": {"run": 300, "name": "matrix / Vivado on Hetzner: build (ci/bitstream.sh c64u)", "status": "completed"}}]},
    "handover": {"servers": [srv()], "runners": [runner()], "runs": [own, run(201, "pending")]},
    "nohandover": {"servers": [srv()], "runners": [runner()], "runs": [run(200, jobs=[START, RESULT_LIVE]), run(201, "pending")]},
    "adopt": {"servers": [srv(lease="100-1")], "runners": [runner()], "runs": [run(100, "completed"), own]},
    "race": {"servers": [srv()], "runners": [runner()], "runs": [own, run(300, branch="y")],
             "events": [{"at": C + 55 * 60 + 3, "server_labels": {"id": 11, "drop": ["state"], "set": {"lease": "300-1", "leased": str(C + 55 * 60 + 3)}}}]},
    "sweep": {"servers": [srv(lease="100-1"), srv(sid=12, lease="300-1", rid=8, name="gh-vr-300-1", label="viv-bbb")],
              "runners": [runner(), runner(8, "gh-vr-300-1", labels=("viv-bbb",)), runner(9, "gh-vr-old-1", status="offline", labels=("viv-ccc",))],
              "runs": [run(100, "completed"), run(300, branch="y")]},
    "attachbad": {"servers": [srv()], "runners": [runner(labels=("viv-aaa", "self-hosted"))], "runs": [own]},
    "foreign": {"servers": [srv(lease="100-1"), other], "runners": [runner()], "runs": [run(100, "completed"), own]},
    # its runner listed as well: only the server's repo label may keep it out (a lease would take it, attach would accept it)
    "foreignonly": {"servers": [other], "runners": [runner(27, "gh-vr-900-1", labels=("viv-zzz",))], "runs": [run(100, "completed")]},
}
w = dict(W[sys.argv[1]])
w["now"] = NOW
json.dump(w, open(sys.argv[2], "w"), indent=1)
PY
# q WORLD EXPR: the Python expression over the world file (w; C = server 11's creation for the default age) is true
cat > "$U/q.py" <<'PY'
import json, sys
w = json.load(open(sys.argv[1]))
C = 1800000000 - 20 * 60
srv = {s["id"]: s for s in w["servers"]}
gone = {d["id"]: d for d in w.get("deleted", [])}
sys.exit(0 if eval(sys.argv[2]) else 1)
PY
q() { python3 -I "$U/q.py" "$@"; }
# vs D SCENARIO CMD...: run D/vivado_server.py on a fresh world of SCENARIO; the world stays in $U/SCENARIO.json, the output in $U/SCENARIO.log
vs() {
  local d=$1 sc=$2 rc=0
  shift 2
  python3 -I "$U/mkworld.py" "$sc" "$U/$sc.json"
  GITHUB_STEP_SUMMARY="$U/$sc.summary" python3 -I "$d/vivado_server.py" --fake "$U/$sc.json" "$@" > "$U/$sc.log" 2>&1 || rc=$?
  [ -n "${MUTANT:-}" ] || cat "$U/$sc.log" >> "$LOG"     # a planted fault's output (a leaked token) stays out of the log the secret checks read
  return "$rc"
}
KEEP=(keep --repo Example/repo --run 200 --attempt 1 --ref x --host hetzner --event push --max-minutes 200)
lease_out() { awk -F= -v k="$1" '$1 == k { print substr($0, length(k) + 2) }' "$U/$2.log"; }

t_deadline() {
  local age want got
  for age_want in 600:55 3300:55 3360:115 6840:115 6960:175 10800:235; do
    age=${age_want%%:*}; want=${age_want##*:}
    got=$(HCLOUD_TOKEN=x python3 -I "$1/vivado_server.py" deadline --created 0 --now "$age" | awk -F= '$1 == "next_mark_minute" { print $2 }')
    [ "$got" = "$want" ] || return 1
  done
}
t_reuse() { vs "$1" reuse lease --repo Example/repo --run 200-1 && [ "$(lease_out reused reuse)" = true ] && [ "$(lease_out server_id reuse)" = 11 ] &&
  q "$U/reuse.json" 'srv[11]["labels"]["lease"] == "200-1" and srv[11]["labels"]["leased"] == "1800000000"'; }
t_guard_before() { vs "$1" age53 lease --repo Example/repo --run 200-1 && [ "$(lease_out reused age53)" = false ] &&
  grep -F -q "before its minute 55" "$U/age53.log" && q "$U/age53.json" 'srv[11]["labels"]["lease"] == "100-1"'; }
t_guard_after() { vs "$1" age56 lease --repo Example/repo --run 200-1 && [ "$(lease_out reused age56)" = false ] &&
  grep -F -q "after its minute 55" "$U/age56.log" && vs "$1" age58 lease --repo Example/repo --run 200-1 && [ "$(lease_out reused age58)" = true ]; }
t_not_closing() { vs "$1" closing lease --repo Example/repo --run 200-1 && [ "$(lease_out reused closing)" = false ] &&
  vs "$1" offline lease --repo Example/repo --run 200-1 && [ "$(lease_out reused offline)" = false ] && grep -F -q "is offline" "$U/offline.log"; }
t_keep55() { vs "$1" keep55 "${KEEP[@]}" && q "$U/keep55.json" 'not w["servers"] and 3300 <= gone[11]["at"] - C < 3360 and not w["runners"]' &&
  grep -F -q "No server of Example/repo is left" "$U/keep55.summary" && grep -F -q "1 started hour(s) at EUR 0.1378" "$U/keep55.summary"; }
t_keep115() { vs "$1" keep115 "${KEEP[@]}" && q "$U/keep115.json" 'not w["servers"] and 6900 <= gone[11]["at"] - C < 6960' &&
  grep -F -q "busy at its minute 55" "$U/keep115.log"; }
t_newer_lease() { vs "$1" newerlease "${KEEP[@]}" && q "$U/newerlease.json" '11 in srv and srv[11]["labels"]["lease"] == "300-1"' &&
  grep -F -q "held by the live run 300-1" "$U/newerlease.log"; }
t_handover() { vs "$1" handover "${KEEP[@]}" && q "$U/handover.json" '11 in srv and w["now"] - 1800000000 < 60' && grep -F -q "handed over" "$U/handover.log" &&
  vs "$1" nohandover "${KEEP[@]}" && q "$U/nohandover.json" 'not w["servers"]'; }
t_adopt() { vs "$1" adopt keep --repo Example/repo --run 200 --attempt 1 --ref x --host builder --event push --max-minutes 200 &&
  grep -F -q "adopted server 11" "$U/adopt.log" && q "$U/adopt.json" 'not w["servers"] and 3300 <= gone[11]["at"] - C < 3360'; }
t_race() { vs "$1" race "${KEEP[@]}" && q "$U/race.json" '11 in srv and srv[11]["labels"]["lease"] == "300-1" and "state" not in srv[11]["labels"]' &&
  grep -F -q "taken meanwhile" "$U/race.log"; }
t_sweep() { vs "$1" sweep sweep --repo Example/repo && q "$U/sweep.json" 'list(srv) == [12] and 11 in gone and sorted(r["id"] for r in w["runners"]) == [8]'; }
t_attach() { ! vs "$1" attachbad attach --repo Example/repo --server-id 11 && grep -F -q "not only its own one" "$U/attachbad.log" &&
  q "$U/attachbad.json" 'not w["runners"]'; }
# this repository's servers only: the sweep and a keeper delete this repository's idle server and leave the other repository's, a lease never
# takes it, attach refuses it
t_foreign_sweep() { vs "$1" foreign sweep --repo Example/repo && q "$U/foreign.json" '(list(srv) == [21] and 11 in gone and 21 not in gone and
  srv[21]["labels"]["lease"] == "100-1" and "state" not in srv[21]["labels"])'; }
t_foreign_keep() { vs "$1" foreign keep --repo Example/repo --run 200 --attempt 1 --ref x --host builder --event push --max-minutes 200 &&
  q "$U/foreign.json" 'list(srv) == [21] and 11 in gone and srv[21]["labels"]["lease"] == "100-1"' && ! grep -F -q "server 21" "$U/foreign.log"; }
t_foreign_lease() { vs "$1" foreignonly lease --repo Example/repo --run 200-1 && [ "$(lease_out reused foreignonly)" = false ] &&
  q "$U/foreignonly.json" 'srv[21]["labels"]["lease"] == "100-1"'; }
t_foreign_attach() { ! vs "$1" foreignonly attach --repo Example/repo --server-id 21 --timeout 30 && grep -F -q "is not a Vivado server of Example/repo" "$U/foreignonly.log"; }
t_none_left() { vs "$1" foreignonly keep --repo Example/repo --run 200 --attempt 1 --ref x --host builder --event push --max-minutes 200 &&
  grep -F -q "No server of Example/repo is left." "$U/foreignonly.log" && q "$U/foreignonly.json" '21 in srv'; }
# the label rule (D: the scripts, F: the workflows)
t_label_workflow() { python3 - "$2/matrix.yml" <<'PY'
import sys, yaml
j = yaml.safe_load(open(sys.argv[1]))["jobs"]
sys.exit(0 if j["hz_vivado"]["runs-on"] == ["${{ needs.hz_start.outputs.label }}"]
         and not any("self-hosted" in str(x.get("runs-on", "")) for x in j.values()) else 1)
PY
}
# shellcheck disable=SC2016  # the quoted $RUNNER_LABEL is text of the user data, not shell
t_label_userdata() {
  local l
  l=$(awk '/\.\/config\.sh/ { f = 1 } f { print } f && !/\\$/ { exit }' "$1/user-data-runner.sh" | tr -d '\\\n')
  [[ "$l" == *"--no-default-labels"* ]] && [ "$(grep -o -- '--labels' <<< "$l" | wc -l | tr -d ' ')" = 1 ] && [[ "$l" == *'--labels "$RUNNER_LABEL"'* ]]
}
t_label_refuse() {
  printf '%s' "$REGTOK" > "$U/reg"
  ! "$1/ghrunner.sh" runner-data --reg-file "$U/reg" --repo Example/repo --name n1 --label self-hosted --cap-minutes 360 --out "$U/ud1" > /dev/null 2>&1 &&
  ! "$1/ghrunner.sh" runner-data --reg-file "$U/reg" --repo Example/repo --name n1 --label X64 --cap-minutes 360 --out "$U/ud2" > /dev/null 2>&1 &&
  [ ! -e "$U/ud1" ] && [ ! -e "$U/ud2" ]
}
# the job-started hook, cut out of the user data and run with the variables a job gives it
t_hook() {
  local h=$U/hook.sh
  { echo 'want=Example/repo'; awk "/<<'HOOK'/ { f = 1; next } /^HOOK$/ { f = 0 } f" "$1/user-data-runner.sh"; } > "$h"
  hk() { env -i GITHUB_EVENT_NAME="$1" GITHUB_REPOSITORY="$2" GITHUB_WORKFLOW_REF="$3" bash -e "$h" > /dev/null 2>&1; }
  hk push Example/repo "Example/repo/.github/workflows/pipeline.yml@refs/heads/k-hetzner" &&
  hk workflow_dispatch Example/repo "Example/repo/.github/workflows/pipeline.yml@refs/heads/main" &&
  hk push Example/repo "Example/repo/.github/workflows/pipeline.yml@refs/tags/v1.0.0" &&
  ! hk pull_request Example/repo "Example/repo/.github/workflows/pipeline.yml@refs/pull/7/merge" &&
  ! hk pull_request_target Example/repo "Example/repo/.github/workflows/pipeline.yml@refs/heads/main" &&
  ! hk push Example/repo "Example/repo/.github/workflows/evil.yml@refs/heads/x" &&
  ! hk push Fork/repo "Fork/repo/.github/workflows/pipeline.yml@refs/heads/main"
}
# the registration token: in its file (mode 600) and, under Actions, in its ::add-mask:: line, nowhere else; the user data carries it
t_regtoken() {
  local o=$U/regtok.log
  rm -f "$U/reg2" "$U/ud3"
  GITHUB_ACTIONS=true "$1/ghrunner.sh" --dry-run reg-token --repo Example/repo --out "$U/reg2" > "$o" 2>&1 &&
  "$1/ghrunner.sh" runner-data --reg-file "$U/reg2" --repo Example/repo --name gh-vr-1-1 --label viv-abc --cap-minutes 360 --out "$U/ud3" >> "$o" 2>&1 &&
  { [ -n "${MUTANT:-}" ] || cat "$o" >> "$LOG"; } && grep -F -q "::add-mask::$REGTOK" "$o" && only_masked "$REGTOK" "$o" && [ "$(cat "$U/reg2")" = "$REGTOK" ] &&
  [ "$(find "$U/reg2" -perm 600 | wc -l | tr -d ' ')" = 1 ] && grep -F -q "REG='$REGTOK'" "$U/ud3" && bash -n "$U/ud3" &&
  awk '/@[A-Z_]+@/ { bad = 1 } END { exit bad }' "$U/ud3" && [ "$(wc -c < "$U/ud3" | tr -d ' ')" -le 32768 ] &&
  grep -F -q 'RUNNER_LABEL=viv-abc' "$U/ud3" && grep -F -q 'CAP_MINUTES=360' "$U/ud3"
}
t_k2_tokens() { ! grep -F -q -e "$HCLOUD_TOKEN" -e "$RUNNER_ADMIN_TOKEN" -e "$GH_READ_TOKEN" "$U"/*.log "$U"/*.summary 2> /dev/null; }
k2_leak() { t_keep55 "$@" || true; t_k2_tokens; }

# the App's installation token (apptoken.sh --dry-run), the JWT signed with a key made here and checked against its public half
openssl genrsa -out "$U/app.pem" 2048 2> /dev/null
openssl rsa -in "$U/app.pem" -pubout -out "$U/app.pub" 2> /dev/null
cat > "$U/jwt.py" <<'PY'
import base64, json, sys
jwt, sigfile = sys.argv[1], sys.argv[2]
def d(x):
    return base64.urlsafe_b64decode(x + "=" * (-len(x) % 4))
h, p, s = jwt.split(".")
h, p = json.loads(d(h)), json.loads(d(p))
open(sigfile, "wb").write(d(s))
sys.exit(0 if h == {"alg": "RS256", "typ": "JWT"} and p["iss"] == "6009071" and p["exp"] - p["iat"] == 600 else 1)
PY
cat > "$U/mint.py" <<'PY'
import sys, time
sys.path.insert(0, sys.argv[1])
import vivado_server as v
r = v.Real("Example/repo")
a = r.token("RUNNER_ADMIN_TOKEN")
b = r.token("RUNNER_ADMIN_TOKEN")
r.minted["RUNNER_ADMIN_TOKEN"] = (a, time.time() - 46 * 60)
c = r.token("RUNNER_ADMIN_TOKEN")
sys.exit(0 if a == b == c == "ghs_FAKEINSTALLATIONTOKENdryrunonly0123" else 1)
PY
t_apptoken() {
  local o=$U/apptoken.log out=$U/apptoken.out jwt tok=ghs_FAKEINSTALLATIONTOKENdryrunonly0123
  rm -f "$out"
  GITHUB_ACTIONS=true EPH_APP_ID=6009071 EPH_APP_KEY="$(cat "$U/app.pem")" "$1/apptoken.sh" --dry-run --repo Example/repo \
    --permission administration=write --outputs "$out" > "$o" 2>&1 || return 1
  [ -n "${MUTANT:-}" ] || cat "$o" >> "$LOG"
  jwt=$(awk 'index($0, "::add-mask::") == 1 { print substr($0, 13); exit }' "$o")     # the first mask line: the JWT
  python3 -I "$U/jwt.py" "$jwt" "$U/jwt.sig" &&
  printf '%s' "${jwt%.*}" | openssl dgst -sha256 -verify "$U/app.pub" -signature "$U/jwt.sig" > /dev/null &&
  [ "$(cat "$out")" = "token=$tok" ] && grep -F -q "::add-mask::$tok" "$o" && only_masked "$tok" "$o" && only_masked "$jwt" "$o" &&
  ! grep -F -q "PRIVATE KEY" "$o" && grep -F -q '"administration": "write"' "$o" && grep -F -q '"repo"' "$o"
}
# the token's form: GitHub does not fix it; a longer one with dots and dashes passes, one with a quote, a backslash or a blank is refused
t_tokform() {
  local t ok=0
  for t in 'ghs_Ab0.cD-1eF_2.gH-3iJ_4.kL-5mN_6.oP-7qR_8.sT-9uV' 'ghs_Ab0cD1eF2gH3iJ4"kL5mN6oP7' 'ghs_Ab0cD1eF2gH3iJ4\kL5mN6oP7' 'ghs_Ab0cD1eF2 gH3iJ4kL5mN6oP7'; do
    if EPH_FAKE_APP_TOKEN=$t EPH_APP_ID=6009071 EPH_APP_KEY="$(cat "$U/app.pem")" "$1/apptoken.sh" --dry-run --repo Example/repo --print \
      > "$U/tokform.out" 2> "$U/tokform.log" && [ "$(cat "$U/tokform.out")" = "$t" ]; then ok=$((ok + 1)); fi
  done
  [ "$ok" = 1 ] && EPH_FAKE_APP_TOKEN='ghs_Ab0.cD-1eF_2.gH-3iJ_4.kL-5mN_6.oP-7qR_8.sT-9uV' EPH_APP_ID=6009071 EPH_APP_KEY="$(cat "$U/app.pem")" \
    "$1/apptoken.sh" --dry-run --repo Example/repo --print > /dev/null 2>&1
}
# the registration token's form: a longer one with dots and dashes goes into the user data; an apostrophe, a quote, a backslash or a blank is refused
t_regform() {
  local t ok=0 i=0
  for t in 'AB0.cD-1eF_2.gH-3iJ_4.kL-5mN_6.oP-7qR_8.sT-9uV' "AB0cD1eF2gH3iJ4'kL5mN6oP7" 'AB0cD1eF2gH3iJ4"kL5mN6oP7' 'AB0cD1eF2gH3iJ4\kL5mN6oP7' 'AB0cD1eF2 gH3iJ4kL5mN6oP7'; do
    i=$((i + 1)); printf '%s' "$t" > "$U/rf$i"
    if "$1/ghrunner.sh" runner-data --reg-file "$U/rf$i" --repo Example/repo --name gh-vr-1-1 --label viv-0123456789abcdef01234567 \
      --cap-minutes 360 --out "$U/rfud$i" > "$U/rf$i.log" 2>&1 && grep -F -q "REG='$t'" "$U/rfud$i" && bash -n "$U/rfud$i"; then ok=$((ok + 1)); fi
  done
  [ "$ok" = 1 ] && [ -s "$U/rfud1" ]
}
# vivado_server.py mints through apptoken.sh when EPH_APP_KEY is set, keeps the token, mints again when it is TOKEN_AGE_S old; the token only masked
t_mint() {
  local o=$U/mint.log
  GITHUB_ACTIONS=true EPH_DRY_RUN=1 EPH_APP_ID=6009071 EPH_APP_KEY="$(cat "$U/app.pem")" RUNNER_ADMIN_TOKEN='' \
    python3 -I "$U/mint.py" "$1" > "$o" 2>&1 || return 1
  [ -n "${MUTANT:-}" ] || cat "$o" >> "$LOG"
  [ "$(grep -c "a new installation token" "$o")" = 2 ] && only_masked ghs_FAKEINSTALLATIONTOKENdryrunonly0123 "$o" &&
  grep -F -q "::add-mask::ghs_FAKEINSTALLATIONTOKENdryrunonly0123" "$o"
}

t_noupgrade() { grep -F -q 'systemctl disable --now apt-daily.timer apt-daily-upgrade.timer' "$1/user-data-runner.sh" &&
  grep -F -q "nrconf{restart} = 'l';" "$1/user-data-runner.sh"; }
# the live Vivado log (vivado_follow.py): a writer plays a Vivado log into two designs' files, slowly; the follower prints the progress lines
# at once (the first is there while the writer still sleeps), leaves the rest out, prefixes the design, prints a last line without newline,
# and ends by itself when the writer is gone, also when it is killed
mkdir -p "$U/fw/designs/c64_kawari/build" "$U/fw/designs/other/build"
cat > "$U/fw/play.sh" <<'SH'
#!/bin/bash
# play.sh DIR: writes the logs as Vivado would, with pauses
a=$1/designs/c64_kawari/build/vivado.log b=$1/designs/other/build/vivado.log
printf '%s\n' '#-----------------------------------------------------------' 'Command: synth_design -top top -part xc7a50tfgg484-1' 'INFO: [Synth 8-7079] Multithreading enabled' >> "$a"
sleep 3
printf '%s\n' 'Start Handling Custom Attributes' 'WARNING: [Synth 8-7129] Port x in module y is either unconnected' 'Finished RTL Elaboration : Time (s): cpu = 00:00:10' \
  'synth_design completed successfully' 'synth_design: Time (s): cpu = 00:01:39 ; elapsed = 00:01:40' 'Phase 1 Placer Initialization' \
  'Phase 1 Placer Initialization | Checksum: 1a2b3c' 'INFO: [Place 30-746] Post Placement Timing Summary WNS=-0.358.' \
  'Starting Routing Task' ' Number of Nodes with overlaps = 1234' 'INFO: [Route 35-416] Intermediate Timing Summary | WNS=0.012 | TNS=0.000 |' \
  'CRITICAL WARNING: [Vivado 12-4739] create_clock:No valid object(s) found' 'Time (s): cpu = 00:00:01 ; elapsed = 00:00:01 . Memory (MB): peak = 1' >> "$a"
printf '%s\n' '=== other (c64u)' 'Command: place_design -directive ExtraTimingOpt' >> "$b"
printf '%s' 'ERROR: [Place 30-99] Placer failed with error' >> "$b"
sleep "${2:-1}"
SH
chmod +x "$U/fw/play.sh"
follow_run() {   # follow_run E-DIR KILL: the writer, the follower beside it; KILL=1 kills the writer while it sleeps
  local d=$U/fw wp fp n=0
  rm -f "$d"/designs/*/build/vivado.log "$d/out" "$d/early"
  "$d/play.sh" "$d" 30 & wp=$!
  python3 -I "$1/vivado_follow.py" --pid "$wp" --interval 0.2 "$d/designs/c64_kawari/build/vivado.log" "$d/designs/other/build/vivado.log" > "$d/out" 2>&1 & fp=$!
  sleep 1.5
  cp "$d/out" "$d/early"
  if [ "$2" = 1 ]; then sleep 3; kill -9 "$wp"; else sleep 3; kill "$wp"; fi
  wait "$wp" 2> /dev/null || true
  while kill -0 "$fp" 2> /dev/null && [ "$n" -lt 20 ]; do sleep 0.25; n=$((n + 1)); done
  if kill -0 "$fp" 2> /dev/null; then kill "$fp"; wait "$fp" 2> /dev/null; return 1; fi   # it did not end by itself
  wait "$fp"
}
t_follow() {
  local d=$U/fw
  follow_run "$1" 0 || return 1
  [ -n "${MUTANT:-}" ] || cat "$d/out" >> "$LOG"
  grep -F -x -q 'c64_kawari | Command: synth_design -top top -part xc7a50tfgg484-1' "$d/early" &&
  [ "$(cat "$d/out")" = "c64_kawari | Command: synth_design -top top -part xc7a50tfgg484-1
c64_kawari | Start Handling Custom Attributes
c64_kawari | Finished RTL Elaboration : Time (s): cpu = 00:00:10
c64_kawari | synth_design completed successfully
c64_kawari | synth_design: Time (s): cpu = 00:01:39 ; elapsed = 00:01:40
c64_kawari | Phase 1 Placer Initialization
c64_kawari | INFO: [Place 30-746] Post Placement Timing Summary WNS=-0.358.
c64_kawari | Starting Routing Task
c64_kawari |  Number of Nodes with overlaps = 1234
c64_kawari | INFO: [Route 35-416] Intermediate Timing Summary | WNS=0.012 | TNS=0.000 |
c64_kawari | CRITICAL WARNING: [Vivado 12-4739] create_clock:No valid object(s) found
other | === other (c64u)
other | Command: place_design -directive ExtraTimingOpt
other | ERROR: [Place 30-99] Placer failed with error" ]
}
t_follow_killed() { follow_run "$1" 1 && grep -F -q 'other | ERROR: [Place 30-99] Placer failed with error' "$U/fw/out"; }

# the parity verdict (vivado_parity.py): two entries made here (c64_kawari and a second design without a timestamp); the same -> 0; 8 bytes of
# c64_kawari may differ, 9 not, none of the other design; another WNS, another LUT count, another key, a missing bitstream, no design -> 1
mkpar() {   # mkpar DIR: an entry of two designs
  local d=$1 x
  mkdir -p "$d"
  echo 3f0f53ad0077c6ea > "$d/key"
  printf 'c64_kawari 0.079\nother none\n' > "$d/wns.txt"
  for x in c64_kawari other; do
    { printf 'HEADER %s 12:00:00 ' "$x"; printf '\xaa\x99\x55\x66'; head -c 4096 /dev/zero | tr '\0' 'Q'; } > "$d/$x.bit"
    printf '| Slice LUTs                 | 28221 |\n| Slice Registers            | 26027 |\n| Block RAM Tile    |   73 |\n| DSPs           |   38 |\n' > "$d/$x.utilization.rpt"
  done
}
flip() {   # flip FILE OFFSET COUNT: COUNT bytes from OFFSET after the sync word changed
  python3 -I - "$@" <<'PY'
import sys
p, off, n = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
b = bytearray(open(p, "rb").read())
i = b.find(bytes.fromhex("aa995566")) + off
b[i:i + n] = b"R" * n
open(p, "wb").write(bytes(b))
PY
}
t_parity() {
  local e=$1 P=$U/par r=0 c
  rm -rf "$P"; mkpar "$P/b"
  par() { rm -rf "$P/h"; cp -R "$P/b" "$P/h"; "$@"; python3 -I "$e/vivado_parity.py" "$P/h" "$P/b" > "$P/out.md"; }
  par true || return 1
  grep -F -q "**Parity: yes.**" "$P/out.md" || return 1
  par flip "$P/h/c64_kawari.bit" 100 8 || return 1
  for c in "flip $P/h/c64_kawari.bit 100 9" "flip $P/h/other.bit 100 1" "sed -i.o s/0.079/-0.001/ $P/h/wns.txt" \
           "sed -i.o s/28221/28222/ $P/h/c64_kawari.utilization.rpt" "sed -i.o s/3f0f53ad0077c6ea/1b38e084096dda68/ $P/h/key" "rm $P/h/other.bit"; do
    # shellcheck disable=SC2086  # the command and its arguments
    if par $c; then r=1; fi
    grep -F -q "**Parity: NO.**" "$P/out.md" || r=1
  done
  # no design in either entry is no parity
  rm -rf "$P/e1" "$P/e2"; mkdir -p "$P/e1" "$P/e2"; echo k > "$P/e1/key"; echo k > "$P/e2/key"
  if python3 -I "$e/vivado_parity.py" "$P/e1" "$P/e2" > "$P/out.md"; then r=1; fi
  [ "$r" = 0 ]
}

K2_CHECKS=(
  "hcloud.sh delete: another repository's server named by id is left alone; no delete without --repo|t_hc_foreign"
  "hcloud.sh delete: a selector without this repository's term is refused; one with it deletes its server and the IP it left|t_hc_selector"
  "deadline: minute 55, 115, 175, 235 of the paid hours|t_deadline"
  "lease: an idle server of a finished run is taken again (lease, leased written)|t_reuse"
  "lease: none within 3 minutes before its minute 55|t_guard_before"
  "lease: none while its keeper decides (minute 56), again after (minute 58)|t_guard_after"
  "lease: no closing server, no offline runner|t_not_closing"
  "keep: an idle server deleted at minute 55, its registration with it; the summary says none is left|t_keep55"
  "keep: a busy server kept at 55, deleted at 115|t_keep115"
  "keep: a server a newer run leased is left to that run|t_newer_lease"
  "keep: handed over to a newer waiting run of the ref once Result is done, not before|t_handover"
  "keep: a server whose holder is over is adopted and deleted at 55|t_adopt"
  "keep: a run that takes the server while it is being closed keeps it|t_race"
  "sweep: the idle orphan and a stray registration go, the held server stays|t_sweep"
  "attach: a runner with a label more is refused and deregistered|t_attach"
  "other repository: the sweep deletes this repository's idle server and leaves the other's|t_foreign_sweep"
  "other repository: a keeper adopts and deletes this repository's server only|t_foreign_keep"
  "other repository: a lease never takes its server|t_foreign_lease"
  "other repository: attach refuses its server|t_foreign_attach"
  "keep: a keeper that found nothing says in its log that no server is left|t_none_left"
  "label rule: hz_vivado runs on the run's label alone, no self-hosted anywhere|t_label_workflow"
  "label rule: the runner registers with its one label and --no-default-labels|t_label_userdata"
  "label rule: runner-data refuses self-hosted and X64|t_label_refuse"
  "job-started hook: push and dispatch runs of pipeline.yml only|t_hook"
  "registration token: its file and its mask line only, in the user data|t_regtoken"
  "App token: a JWT signed RS256 by the App's key (verified), the token in the outputs and masked, the key nowhere|t_apptoken"
  "App token in vivado_server.py: minted once, kept, minted again after 45 min, only masked|t_mint"
  "App token: a longer form with dots and dashes passes; a quote, a backslash or a blank is refused|t_tokform"
  "registration token: a longer form goes into the user data; an apostrophe, a quote, a backslash or a blank is refused|t_regform"
  "user data: no package upgrades, no service restarts while the server lives|t_noupgrade"
  "live Vivado log: the progress lines at once, the rest left out, the design in front, a last line without newline; ends with the writer|t_follow"
  "live Vivado log: ends by itself when the writer is killed|t_follow_killed"
  "parity: the same entry passes, 8 bytes of c64_kawari may differ; 9 bytes, the other design, WNS, LUTs, key, a missing bitstream, no design fail|t_parity"
)
for c in "${K2_CHECKS[@]}"; do check "${c%%|*}" "${c##*|}" "$E" "$WFD"; done
check "K2 logs and summaries: no token" t_k2_tokens

# the negative controls: each check above run on a copy with one planted fault (FILE, the text, its replacement) must fail
mutant() {
  local name=$1 file=$2 old=$3 new=$4 fn=$5 m=$W/mut rc=0
  rm -rf "$m"; mkdir -p "$m/e" "$m/wf"
  cp -R "$E/." "$m/e/"; cp -R "$WFD/." "$m/wf/"
  case "$file" in wf/*) f=$m/$file ;; *) f=$m/e/$file ;; esac
  python3 -I - "$f" "$old" "$new" <<'PY' || { result 1 "negative control ($name): the plant does not fit"; return; }
import sys
p, old, new = sys.argv[1:]
s = open(p).read()
sys.exit(1) if s.count(old) != 1 else open(p, "w").write(s.replace(old, new))
PY
  ( export MUTANT=1; "$fn" "$m/e" "$m/wf" ) > /dev/null 2>&1 || rc=$?
  if [ "$rc" = 0 ]; then result 1 "negative control ($name): the check passed on the broken copy"; else result 0 "negative control ($name): fails"; fi
}
# shellcheck disable=SC2016  # the planted texts are code of the copies, not shell here
mutant "hcloud.sh deletes any repository's server" hcloud.sh 'if [ "$purpose" != gh-ephemeral ] || [ "$repo" != "$want" ]; then' 'if false; then' t_hc_foreign
# shellcheck disable=SC2016
mutant "hcloud.sh takes a selector without this repository" hcloud.sh '  case "$terms" in *,repo="$2",* | *,repo=="$2",*) ;; *) die' '  case "$terms" in *) ;; esac; case x in y) die' t_hc_selector
mutant "minute 60 instead of 55" vivado_server.py "MARK_S = 55 * 60" "MARK_S = 60 * 60" t_deadline
mutant "lease never takes" vivado_server.py "            cands.append(s)" "            pass" t_reuse
mutant "no guard before minute 55" vivado_server.py "GUARD_BEFORE_S = 3 * 60" "GUARD_BEFORE_S = 0" t_guard_before
mutant "no guard after minute 55" vivado_server.py "GUARD_AFTER_S = 2 * 60" "GUARD_AFTER_S = 0" t_guard_after
mutant "a closing server taken" vivado_server.py '    return labels_of(s).get("state") == "closing"' '    return False' t_not_closing
mutant "no decision window" vivado_server.py "DECIDE_S = 60" "DECIDE_S = 0" t_keep55
mutant "a busy runner counts as idle" vivado_server.py 'if r and r.get("busy"):' 'if False:' t_keep115
mutant "a live run's server adopted" vivado_server.py 'elif holder is None or w.run_status(holder) == "completed":' 'elif True:' t_newer_lease
mutant "no hand-over" vivado_server.py 'if mine and newer_waiting(w, a) and own_rest_done(w, a):' 'if False:' t_handover
mutant "hand-over before Result" vivado_server.py 'if mine and newer_waiting(w, a) and own_rest_done(w, a):' 'if mine and newer_waiting(w, a):' t_handover
mutant "adoption writes no lease" vivado_server.py '                L["lease"] = me' '                pass' t_adopt
mutant "no wait before the recheck" vivado_server.py "RECHECK_S = 10" "RECHECK_S = 0" t_race
mutant "the sweep deletes a held server" vivado_server.py 'if holder is not None and w.run_status(holder) != "completed":' 'if False:' t_sweep
mutant "attach takes any labels" vivado_server.py 'if got != [label]:' 'if False:' t_attach
mutant "the selector without this repository (sweep)" vivado_server.py 'self.sel = "purpose=gh-ephemeral,role=%s,repo=%s" % (ROLE, repo.replace("/", "."))' 'self.sel = "purpose=gh-ephemeral,role=%s" % ROLE' t_foreign_sweep
mutant "the selector without this repository (keep)" vivado_server.py 'self.sel = "purpose=gh-ephemeral,role=%s,repo=%s" % (ROLE, repo.replace("/", "."))' 'self.sel = "purpose=gh-ephemeral,role=%s" % ROLE' t_foreign_keep
mutant "the selector without this repository (lease)" vivado_server.py 'self.sel = "purpose=gh-ephemeral,role=%s,repo=%s" % (ROLE, repo.replace("/", "."))' 'self.sel = "purpose=gh-ephemeral,role=%s" % ROLE' t_foreign_lease
mutant "a server of any repository read" vivado_server.py '        if (s.get("labels") or {}).get("repo") != self.repo.replace("/", ".") or (s.get("labels") or {}).get("role") != ROLE:' '        if False:' t_foreign_attach
mutant "the keeper silent when it found nothing" vivado_server.py '            note("No server of %s is left." % a.repo)' '            pass' t_none_left
mutant "self-hosted on hz_vivado" wf/matrix.yml "runs-on: ['\${{ needs.hz_start.outputs.label }}']" "runs-on: ['\${{ needs.hz_start.outputs.label }}', self-hosted]" t_label_workflow
# shellcheck disable=SC2016
mutant "default labels on the runner" user-data-runner.sh '--labels "$RUNNER_LABEL" --no-default-labels' '--labels "$RUNNER_LABEL"' t_label_userdata
mutant "self-hosted allowed" ghrunner.sh '    self-hosted | linux | windows' '    linux | windows' t_label_refuse
# shellcheck disable=SC2016
mutant "the hook admits every event" user-data-runner.sh 'case "$ev" in push | workflow_dispatch) ;; *) ok=0 ;; esac' 'case "$ev" in *) ;; esac' t_hook
# shellcheck disable=SC2016
mutant "the registration token printed" ghrunner.sh '  emit expires_at "$(jq -r' '  echo "token $tok"; emit expires_at "$(jq -r' t_regtoken
# shellcheck disable=SC2016
mutant "the JWT not masked" apptoken.sh '  if in_actions; then echo "::add-mask::$jwt"; fi' '' t_apptoken
mutant "the JWT signed with SHA-1" apptoken.sh 'openssl dgst -sha256 -sign' 'openssl dgst -sha1 -sign' t_apptoken
# shellcheck disable=SC2016
mutant "the App's key in the log" apptoken.sh '  rm -f "$EPH_TMP/app.pem"' '  cat "$EPH_TMP/app.pem" >&2; rm -f "$EPH_TMP/app.pem"' t_apptoken
# shellcheck disable=SC2016
mutant "any token form taken" apptoken.sh '  case "$tok" in *[!!-~]*' '  case "$tok" in NONE' t_tokform
# shellcheck disable=SC2016
mutant "any registration token form taken" ghrunner.sh '  case "$1" in *[!!-~]*' '  case "$1" in NONE' t_regform
mutant "upgrades left on" user-data-runner.sh 'systemctl disable --now apt-daily.timer apt-daily-upgrade.timer' 'true' t_noupgrade
mutant "the follower leaves out ERROR" vivado_follow.py '  | (?:ERROR|CRITICAL\ WARNING):.*' '  | CRITICAL\ WARNING:.*' t_follow
mutant "the follower buffers its output" vivado_follow.py '            sys.stdout.flush()' '            pass' t_follow
mutant "the follower never ends" vivado_follow.py '    while alive(a.pid):' '    while True:' t_follow_killed
mutant "the follower drops the last line" vivado_follow.py '            if last and self.part[p]:' '            if False:' t_follow
mutant "the follower prints every line" vivado_follow.py '        if FILTER.match(line):' '        if True:' t_follow
mutant "parity ignores 9 bytes in c64_kawari" vivado_parity.py 'TIMESTAMPED = {"c64_kawari": 8}' 'TIMESTAMPED = {"c64_kawari": 9}' t_parity
mutant "parity ignores WNS" vivado_parity.py '        good_wns = design in wh and wh.get(design) == wb.get(design)' '        good_wns = True' t_parity
mutant "parity ignores the key" vivado_parity.py '    if kh != kb or kh == "-":' '    if False:' t_parity
mutant "parity passes with no design" vivado_parity.py '    if not names:
        ok = False' '    if not names:
        pass' t_parity
mutant "the token kept forever" vivado_server.py "TOKEN_AGE_S = 45 * 60" "TOKEN_AGE_S = 10 ** 9" t_mint
mutant "the minted token printed" vivado_server.py '            tok = rest[0].strip()' '            tok = rest[0].strip()
            print(tok)' t_mint
mutant "the fake log prints the token" vivado_server.py '        if not os.environ.get(tokvar, ""):
            raise Fail("%s is not set" % tokvar)
        u = urllib.parse.urlparse(path)' '        note(os.environ.get(tokvar, ""))
        u = urllib.parse.urlparse(path)' k2_leak

# ---- secrets
check "log: no Hetzner token" not_in "$HCLOUD_TOKEN" "$LOG"
check "log: no GitHub token" not_in "$RUNNER_ADMIN_TOKEN" "$LOG"
check "log: the registration token only in its ::add-mask:: line" only_masked "$REGTOK" "$LOG"
check "log: no root password" not_in "$ROOTPW" "$LOG"
check "outputs: no registration token, no root password" bash -c "! grep -F -q -e '$REGTOK' -e '$ROOTPW' '$OUT'"
GA=$W/actions.log
GITHUB_ACTIONS=true "$E/hcloud.sh" --dry-run create --name a --label purpose=gh-ephemeral --label repo=a.b --image 1 --user-data "$W/user-data" > "$GA" 2>&1 || true
check "Actions: root password masked, and only in its ::add-mask:: line" bash -c "grep -F -q '::add-mask::$ROOTPW' '$GA' && $(declare -f only_masked); only_masked '$ROOTPW' '$GA'"
check "Actions: no token" bash -c "! grep -F -q -e '$HCLOUD_TOKEN' -e '$RUNNER_ADMIN_TOKEN' '$GA'"

if command -v shellcheck > /dev/null 2>&1; then check "shellcheck" shellcheck -x "$E"/*.sh; else echo "skip shellcheck (not installed)"; fi

echo "log of the dry run: $(wc -l < "$LOG" | tr -d ' ') lines"
if [ "$fails" -gt 0 ]; then echo "FAILED: $fails"; exit 1; fi
echo "all passed"
