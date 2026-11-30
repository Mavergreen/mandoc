#!/bin/sh
# platform: host-agnostic
#   usage: build.sh OUT     builds the x86_64 and arm64 slices (build-slice.sh) and merges them into OUT, the
#          universal tree the pkg installs at /usr/local/mavergreen/mandoc, with clang22's llvm-lipo; the
#          merged tree passes the compat guard for both arches; prints OUT. On Mac OS X 10.9, whose clang22
#          has no AArch64 backend, OUT is the x86_64 slice alone unless SLICE_ARM64 names an arm64 slice
#          another host built.
set -eu
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$REPO_ROOT/build/versions.sh"
. "$REPO_ROOT/build/msc.sh"
OUT="${1:?usage: build.sh OUT}"
sh "$REPO_ROOT/build/build-slice.sh" --arch x86_64 --out "$WORK/x86_64"
a="$WORK/arm64"
if [ -n "${SLICE_ARM64:-}" ]; then
  a="$SLICE_ARM64"
elif [ "$(uname -s)" = Darwin ] && [ "$(uname -r | cut -d. -f1)" = 13 ]; then
  a=""
else
  sh "$REPO_ROOT/build/build-slice.sh" --arch arm64 --out "$a"
fi
CL="$(sh "$REPO_ROOT/build/fetch-clang22.sh")"
LIPO="$CL/bin/llvm-lipo"; OTOOL="$CL/bin/llvm-otool"; NM="$CL/bin/llvm-nm"; STRINGS="$CL/bin/llvm-strings"
export LIPO OTOOL NM STRINGS
rm -rf "$OUT"; mkdir -p "$(dirname "$OUT")"
if [ -n "$a" ]; then
  sh "$SHIPYARD_SCRIPTS/lipo-merge-tree.sh" --a "$WORK/x86_64" --b "$a" --out "$OUT" --require-archs "x86_64 arm64" >&2
  sh "$REPO_ROOT/build/compat-gate.sh" "$OUT" "x86_64 arm64" >&2
else
  echo "build: no arm64 slice on 10.9; $OUT is x86_64 alone" >&2
  cp -pR "$WORK/x86_64" "$OUT"
fi
echo "$OUT"
