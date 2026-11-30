#!/bin/sh
# platform: host-agnostic
#   usage: conventions.sh     the family conventions gate passes on this repo, and checks it as a product
set -eu
passed=
trap 'rc=$?; [ "$rc" -ne 0 ] || [ -n "$passed" ] || rc=1; exit $rc' EXIT
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$ROOT/build/msc.sh"
fail() { echo "FAIL: $1"; exit 1; }
cd "$ROOT"
out="$(sh "$SHIPYARD_SCRIPTS/check-family-conventions.sh" 2>&1)" \
  || { printf '%s\n' "$out"; fail "the family conventions gate must pass"; }
case "$out" in
  *"nothing to check"*) printf '%s\n' "$out"; fail "the gate must check this repo as a product" ;;
esac
passed=1; echo "PASS: conventions"
