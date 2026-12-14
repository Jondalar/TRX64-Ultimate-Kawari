#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# K9: ci/lib.sh cor_version on fake refs. main, a branch and a pull request give <x.y.z>-dev+<sha8> of software/trx64uk/version.toml, the tag
# v<x.y.z> gives x.y.z, a tag of another number and a version file that is not x.y.z stop with a line; every result is SemVer 2.0 (with a
# pre-release and build part on a dev build), the form the registry accepts.
#   bash ci/test_version.sh
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=lib.sh
source ci/lib.sh
unset GITHUB_REF_NAME GITHUB_REF_TYPE CI_BRANCH CI_REF_TYPE   # the lint job sets CI_BRANCH and CI_REF_TYPE: each case names its own
base="$(sed -n 's/^[[:space:]]*version[[:space:]]*=[[:space:]]*"\([^"]*\)".*$/\1/p' "$TRX64UK_VERSION_FILE" | head -1)"
head="$(git rev-parse HEAD)"
fail=0
semver='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$'
want() {
  if [ "$1" = "$2" ] && [[ "$1" =~ $semver ]]; then echo "ok   $3: $1"; else echo "FAIL $3: '$1', want '$2' (SemVer)"; fail=1; fi
}
stops() {   # label, expected text, then the environment; cor_version must fail with the text on stderr
  local label="$1" text="$2" out; shift 2
  if out="$(env "$@" bash -c 'source ci/lib.sh; cor_version' 2>&1)"; then echo "FAIL $label: printed '$out'"; fail=1
  elif [[ "$out" != *"$text"* ]]; then echo "FAIL $label: '$out', want '$text'"; fail=1
  else echo "ok   $label: $out"; fi
}
want "$(CI_BRANCH=main CI_REF_TYPE=branch cor_version)" "$base-dev+${head:0:8}" "main"
want "$(CI_BRANCH=k9-semver CI_REF_TYPE=branch cor_version)" "$base-dev+${head:0:8}" "a branch"
want "$(CI_BRANCH=pr-12 CI_REF_TYPE=branch cor_version)" "$base-dev+${head:0:8}" "a pull request"
want "$(GITHUB_REF_NAME=main GITHUB_REF_TYPE=branch cor_version)" "$base-dev+${head:0:8}" "main from GitHub's variables"
want "$(CI_BRANCH="v$base" CI_REF_TYPE=tag cor_version)" "$base" "the tag v$base"
want "$(GITHUB_REF_NAME="v$base" GITHUB_REF_TYPE=tag cor_version)" "$base" "the tag v$base from GitHub's variables"
stops "a tag of another number" "is not v$base" CI_BRANCH=v99.0.0 CI_REF_TYPE=tag
stops "a tag that is no version" "is not v$base" CI_BRANCH=vfoo CI_REF_TYPE=tag
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/software/trx64uk"
for v in '0.3' '0.03.1' 'v0.3.1' ''; do
  printf 'version = "%s"\n' "$v" > "$tmp/software/trx64uk/version.toml"
  stops "a version file that says '$v'" "not x.y.z" CI_BRANCH=main CI_REF_TYPE=branch CI_DATA_ROOT="$tmp"
done
[ "$fail" -eq 0 ] && echo "test_version: all passed" || { echo "test_version: failed"; exit 1; }
