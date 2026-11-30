#!/bin/sh
# platform: host-agnostic
#   usage: build-slice.sh --arch x86_64|arm64|linux --out DIR
#          Builds one slice of mandoc from the pinned release and installs it, as the pkg lays it out under
#          /usr/local/mavergreen/mandoc, into DIR (replaced): bin/mandoc, demandoc and soelim, bin/man,
#          apropos and whatis and sbin/makewhatis as relative links to mandoc, share/man/man{1,5,7,8} and
#          share/doc/mandoc/LICENSE. x86_64 is macOS 10.9 with clang22 against the 10.9 SDK; arm64 is
#          macOS 11.0 with clang22 against the 11.3 SDK; linux is this Linux host's own cc, for the
#          native archive. The two macOS slices are configured from build/configure-answers.local, so no
#          configure probe runs; on Mac OS X 10.9, the x86_64 slice is also configured with no answers and
#          its config.h must match. The macOS slices pass the compat guard before this exits 0.
#          MAKE names the make (default make).
set -eu
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$REPO_ROOT/build/versions.sh"
. "$REPO_ROOT/build/msc.sh"
ARCH=""; OUT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --arch) [ $# -ge 2 ] || exit 2; ARCH="$2"; shift 2 ;;
    --out) [ $# -ge 2 ] || exit 2; OUT="$2"; shift 2 ;;
    *) echo "build-slice: unknown option $1" >&2; exit 2 ;;
  esac
done
case "$ARCH" in x86_64|arm64|linux) ;; *) echo "usage: build-slice.sh --arch x86_64|arm64|linux --out DIR" >&2; exit 2 ;; esac
[ -n "$OUT" ] || { echo "usage: build-slice.sh --arch x86_64|arm64|linux --out DIR" >&2; exit 2; }
if [ "$ARCH" = linux ] && [ "$(uname -s)" != Linux ]; then
  echo "build-slice: the linux slice is this host's own build, and this host is $(uname -s)" >&2; exit 2
fi

W="$WORK/slice-$ARCH"
rm -rf "$W"; mkdir -p "$W"
src="$(sh "$REPO_ROOT/build/fetch-mandoc.sh" "$W/src")"
jobs="$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2)"

if [ "$ARCH" != linux ]; then
  CL="$(sh "$REPO_ROOT/build/fetch-clang22.sh")"
  sdk="$(sh "$SHIPYARD_SCRIPTS/fetch_sdk.sh" --arch "$ARCH")"
  if [ "$ARCH" = x86_64 ]; then
    cc="$CL/bin/clang -isysroot $sdk"
  else
    # spec: SKILL.md "arm64 is built on Linux" -- clang22's clang.cfg targets x86_64 10.9 alone, so arm64
    #       runs without it, against the 11.3 SDK, linked by ld64.lld
    cc="$CL/bin/clang --no-default-config --target=arm64-apple-macos11.0 -isysroot $sdk -fuse-ld=lld --ld-path=$CL/bin/ld64.lld -Wl,-dead_strip_dylibs"
  fi
  ar="$CL/bin/llvm-ar"
else
  cc="${CC:-cc}"; ar="${AR:-ar}"
fi

common() {  # $1 = the configure.local to write, $2 = with answers (yes|no)
  {
    printf 'CC="%s"\n' "$cc"
    printf 'AR="%s"\n' "$ar"
    printf 'CFLAGS="%s"\n' "-O2 -W -Wall -Wmissing-prototypes -Wstrict-prototypes -Wwrite-strings -Wno-unused-parameter"
    printf 'PREFIX="%s"\n' "$PREFIX"
    printf 'MANDIR="%s"\n' "$PREFIX/share/man"
    printf 'LN="%s"\n' "ln -sf"
    [ "$2" = no ] || cat "$REPO_ROOT/build/configure-answers.local"
  } > "$1"
}

if [ "$ARCH" = linux ]; then
  common "$src/configure.local" no
else
  common "$src/configure.local" yes
fi
(cd "$src" && ./configure) > "$W/configure.out" 2>&1 || { cat "$W/configure.out" >&2; echo "build-slice: configure failed for $ARCH" >&2; exit 1; }
if [ "$ARCH" != linux ] && grep -Eq '^testing [^ ]+ [.][.][.]$' "$src/config.log"; then
  grep -E '^testing [^ ]+ [.][.][.]$' "$src/config.log" >&2
  echo "build-slice: configure ran a probe for $ARCH; build/configure-answers.local must answer every probe the pinned configure makes" >&2
  exit 1
fi

# platform: mandoc's configure runs each probe it compiles, which only a 10.9 host can do for the x86_64 slice
if [ "$ARCH" = x86_64 ] && [ "$(uname -s)" = Darwin ] && [ "$(uname -r | cut -d. -f1)" = 13 ]; then
  rm -rf "$W/probe"; mkdir -p "$W/probe"
  cp -R "$src" "$W/probe/src"
  common "$W/probe/src/configure.local" no
  (cd "$W/probe/src" && ./configure) > "$W/probe/configure.out" 2>&1 \
    || { cat "$W/probe/configure.out" >&2; echo "build-slice: the probing configure failed on 10.9" >&2; exit 1; }
  diff "$W/probe/src/config.h" "$src/config.h" >&2 \
    || { echo "build-slice: on 10.9, configure's own probes disagree with build/configure-answers.local (above)" >&2; exit 1; }
  echo "build-slice: on 10.9, configure's own probes give the config.h the answers give" >&2
fi

(cd "$src" && "${MAKE:-make}" -j "$jobs") > "$W/make.out" 2>&1 || { cat "$W/make.out" >&2; echo "build-slice: make failed for $ARCH" >&2; exit 1; }
(cd "$src" && "${MAKE:-make}" install DESTDIR="$W/dest") > "$W/install.out" 2>&1 \
  || { cat "$W/install.out" >&2; echo "build-slice: make install failed for $ARCH" >&2; exit 1; }
T="$W/dest$PREFIX"
mkdir -p "$T/share/doc/mandoc"
cp "$src/LICENSE" "$T/share/doc/mandoc/LICENSE"
chmod 0444 "$T/share/doc/mandoc/LICENSE"
for l in bin/man bin/apropos bin/whatis sbin/makewhatis share/man/man1/whatis.1; do
  [ -L "$T/$l" ] || { echo "build-slice: $l is not a link; mandoc installs it as one with LN=\"ln -sf\"" >&2; exit 1; }
done
for b in mandoc demandoc soelim; do
  [ -x "$T/bin/$b" ] || { echo "build-slice: no bin/$b after make install" >&2; exit 1; }
done

if [ "$ARCH" != linux ]; then
  LIPO="$CL/bin/llvm-lipo"; OTOOL="$CL/bin/llvm-otool"; NM="$CL/bin/llvm-nm"; STRINGS="$CL/bin/llvm-strings"
  export LIPO OTOOL NM STRINGS
  sh "$REPO_ROOT/build/compat-gate.sh" "$T" "$ARCH" >&2
fi

rm -rf "$OUT"; mkdir -p "$(dirname "$OUT")"
mv "$T" "$OUT"
rm -rf "$W"
echo "build-slice: mandoc $MANDOC_VERSION ($ARCH) -> $OUT" >&2
