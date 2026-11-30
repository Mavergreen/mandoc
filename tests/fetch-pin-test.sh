#!/bin/sh
# platform: host-agnostic
#   usage: fetch-pin-test.sh     fetch-mandoc.sh refuses, before any download, a sha256 pin that is not
#          upstream's line for the UPSTREAM_VERSION tarball
set -eu
passed=
work="$(mktemp -d "${TMPDIR:-/tmp}/mandoc-fetch-pin.XXXXXX")"
trap 'rc=$?; rm -rf "$work"; [ "$rc" -ne 0 ] || [ -n "$passed" ] || rc=1; exit $rc' EXIT
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
fail() { echo "FAIL: $1"; exit 1; }
mkdir -p "$work/repo/components/mandoc"
cp -R "$ROOT/build" "$work/repo/build"
cp "$ROOT/UPSTREAM_VERSION" "$work/repo/"
cp -R "$ROOT/components/clang22" "$work/repo/components/"
printf 'file:///nonexistent/\n' > "$work/repo/components/mandoc/url"
v="$(cat "$ROOT/UPSTREAM_VERSION")"
for line in "SHA256 (mandoc-0.0.1.tar.gz) = 0000000000000000000000000000000000000000000000000000000000000000" \
            "0000000000000000000000000000000000000000000000000000000000000000  mandoc-$v.tar.gz" ""; do
  printf '%s\n' "$line" > "$work/repo/components/mandoc/sha256"
  rc=0; MAVERICKS_BUILD_ROOT="$work/b" sh "$work/repo/build/fetch-mandoc.sh" "$work/out" > "$work/log" 2>&1 || rc=$?
  [ "$rc" -eq 2 ] || { cat "$work/log"; fail "pin '$line' exited $rc, want 2"; }
  grep -q "is not the SHA256 line for mandoc-$v.tar.gz" "$work/log" || { cat "$work/log"; fail "pin '$line' did not say why"; }
done
[ ! -e "$work/b/mavergreen-mandoc/cache/mandoc-$v.tar.gz" ] || fail "a refused pin still downloaded"
passed=1; echo "PASS: fetch-pin-test"
