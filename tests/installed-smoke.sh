#!/bin/sh
# platform: macOS-only -- installs a pkg: installer, pkgutil, sudo
#   usage: installed-smoke.sh <PKG> <VERSION>
#          installs PKG, proves it is VERSION, lints tests/fixtures with the installed mandoc on PATH (on Apple
#          Silicon, its arm64 slice) and reads its manual through MANPATH, then uninstalls it with the mavergreen
#          helper. With no arguments, exits 77.
# spec: shipyard check 29 -- a pkg-shipping repo installs its run's own pkg on 10.9 and runs it before publish
set -eu
passed=
trap 'rc=$?; [ "$rc" -ne 0 ] || [ -n "$passed" ] || rc=1; exit $rc' EXIT
[ "$#" -eq 2 ] || { echo "installed-smoke: needs <PKG> <VERSION>; only an acceptance run passes them; skipping"; passed=1; exit 77; }
pkg=$1 ver=$2
F="$(cd "$(dirname "$0")" && pwd)/fixtures"
P=/usr/local/mavergreen/mandoc
B=/usr/local/mavergreen/bin
# platform: the family's base component installs the mavergreen helper at /usr/local/bin, outside the prefix
helper=/usr/local/bin/mavergreen
fail() { echo "FAIL: $*"; exit 1; }
[ -f "$pkg" ] || fail "no $pkg"
if pkgutil --pkgs | grep -qx dev.mavergreen.mandoc; then fail "this Mac already has a mandoc receipt"; fi

sudo installer -pkg "$pkg" -target /
got="$(pkgutil --pkg-info dev.mavergreen.mandoc | awk '$1 == "version:" { print $2 }')"
[ "$got" = "$ver" ] || fail "the installed dev.mavergreen.mandoc is '$got', want $ver"
"$helper" list | grep -q '^mandoc ' || fail "mavergreen list does not show mandoc"
for b in mandoc demandoc; do [ -x "$B/$b" ] || fail "$B/$b is not on the family PATH"; done
for b in man apropos whatis soelim makewhatis; do [ ! -e "$B/$b" ] || fail "$B/$b shadows the OS's own"; done

run=""
if [ "$(uname -m)" = arm64 ] || [ "$(sysctl -n hw.optional.arm64 2>/dev/null || echo 0)" = 1 ]; then
  file "$P/bin/mandoc" | grep -q 'arm64' || fail "$P/bin/mandoc has no arm64 slice"
  run="arch -arm64"
fi
out="$($run "$B/mandoc" -T lint "$F/sample.1" 2>&1)" || fail "mandoc -T lint sample.1 failed: $out"
[ -z "$out" ] || fail "mandoc -T lint sample.1 reported: $out"
rc=0; out="$($run "$B/mandoc" -T lint "$F/flawed.1" 2>&1)" || rc=$?
[ "$rc" -eq 3 ] || fail "mandoc -T lint flawed.1 exited $rc, want 3: $out"
MANPATH=/usr/local/mavergreen/share/man man -w mandoc | grep -q '^/usr/local/mavergreen/' \
  || fail "man -w mandoc does not find the family's mandoc(1)"
$run "$B/mandoc" -T ascii "$P/share/man/man7/mdoc.7" | grep -q 'semantic markup language' || fail "mandoc cannot render mdoc(7)"
echo "ok: mandoc $ver lints and renders on $(sw_vers -productVersion) $(uname -m)"

sudo "$helper" uninstall mandoc
[ ! -e "$P" ] || fail "uninstall left $P"
[ ! -e "$B/mandoc" ] || fail "uninstall left $B/mandoc"
if pkgutil --pkgs | grep -qx dev.mavergreen.mandoc; then fail "uninstall left the receipt"; fi
passed=1; echo "PASS: installed smoke ($ver)"
