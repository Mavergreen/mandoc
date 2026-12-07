#!/bin/sh
# platform: host-agnostic
#   usage: lint-test.sh [ARCHIVE]     unpacks this host's mandoc archive (default: dist/'s linux-x86_64 one on
#          Linux, its macos one on a Mac) and proves its mandoc runs from there: -T lint passes
#          tests/fixtures/sample.1, reports tests/fixtures/flawed.1's unclosed list with exit 3, and its own
#          mandoc(1) and mdoc(7) render. A Linux archive is installed as install@v1's products: installs it,
#          by shipyard's product-tar.py, which takes only a tree under opt/mavergreen/mandoc/. With no archive
#          in dist/, exits 77.
set -eu
passed=
work="$(mktemp -d "${TMPDIR:-/tmp}/mandoc-lint.XXXXXX")"
trap 'rc=$?; rm -rf "$work"; [ "$rc" -ne 0 ] || [ -n "$passed" ] || rc=1; exit $rc' EXIT
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
F="$ROOT/tests/fixtures"
fail() { echo "FAIL: $1"; exit 1; }
a="${1:-}"
if [ -z "$a" ]; then
  case "$(uname -s)" in
    Linux) pat='mandoc-*-linux-x86_64.tar.gz' ;;
    Darwin) pat='mandoc-*-macos-*.tar.gz' ;;
    *) echo "lint-test: no mandoc archive is built for $(uname -s); skipping"; passed=1; exit 77 ;;
  esac
  for f in "$ROOT"/dist/$pat; do [ -f "$f" ] && a="$f"; done
  [ -n "$a" ] || { echo "lint-test: no dist/$pat; build it first; skipping"; passed=1; exit 77; }
fi
case "$a" in
  *-linux-x86_64.tar.gz)
    pt="${SHIPYARD_SCRIPTS:-/usr/local/mavergreen/shipyard/share/cmake/MavericksShipyard/scripts}/product-tar.py"
    [ -f "$pt" ] || fail "no $pt to install $a as the family does"
    sum="$( (sha256sum "$a" 2>/dev/null || shasum -a 256 "$a") | cut -d' ' -f1)"
    python3 "$pt" "$a" mandoc "$sum" "$work/mandoc" > "$work/pt.log" 2>&1 || { cat "$work/pt.log"; fail "product-tar.py refuses $a"; }
    m="$work/mandoc/bin/mandoc"; [ -f "$m" ] || fail "$a installs no bin/mandoc" ;;
  *)
    tar -xzf "$a" -C "$work"
    m="$(find "$work" -path '*/bin/mandoc' -type f | head -1)" ;;
esac
[ -n "$m" ] || fail "$a holds no bin/mandoc"
man="$(dirname "$(dirname "$m")")/share/man"

out="$("$m" -T lint "$F/sample.1" 2>&1)" || fail "mandoc -T lint sample.1 failed: $out"
[ -z "$out" ] || fail "mandoc -T lint sample.1 reported: $out"
rc=0; out="$("$m" -T lint "$F/flawed.1" 2>&1)" || rc=$?
[ "$rc" -eq 3 ] || fail "mandoc -T lint flawed.1 exited $rc, want 3 (an error): $out"
case "$out" in *"flawed.1:"*"missing end of block"*) ;; *) fail "mandoc -T lint flawed.1 did not name the unclosed list: $out" ;; esac
"$m" -T ascii "$F/sample.1" | grep -q 'a manual page that mandoc lints clean' || fail "mandoc -T ascii did not render sample.1"
for p in man1/mandoc.1 man7/mdoc.7; do
  "$m" -T utf8 "$man/$p" > "$work/out" || fail "mandoc could not render its own $p"
  [ -s "$work/out" ] || fail "mandoc rendered its own $p as nothing"
done
passed=1; echo "PASS: lint-test ($(basename "$a"))"
