#!/bin/sh
# platform: host-agnostic
#   usage: compat-gate.sh TREE "ARCH ..."     the tree's bin/mandoc, demandoc and soelim are exactly those
#          arches, 10.9-safe in x86_64 and at 11.0 in arm64; LIPO, OTOOL, NM and STRINGS name the Mach-O
#          readers (fetch-clang22.sh's llvm-* when unset)
set -eu
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$REPO_ROOT/build/msc.sh"
T="${1:?usage: compat-gate.sh TREE \"ARCH ...\"}"; ARCHS="${2:?usage: compat-gate.sh TREE \"ARCH ...\"}"
if [ -z "${LIPO:-}" ] || [ -z "${OTOOL:-}" ] || [ -z "${NM:-}" ] || [ -z "${STRINGS:-}" ]; then
  CL="$(sh "$REPO_ROOT/build/fetch-clang22.sh")"
  LIPO="$CL/bin/llvm-lipo"; OTOOL="$CL/bin/llvm-otool"; NM="$CL/bin/llvm-nm"; STRINGS="$CL/bin/llvm-strings"
fi
export LIPO OTOOL NM STRINGS
req=""
# spec: build/configure-answers.local -- HAVE_STRTONUM=1 on x86_64 is Recaulk's strtonum, which 10.9's
#       libSystem lacks and clang22's clang.cfg links; the x86_64 slice must define it
case " $ARCHS " in *" x86_64 "*) req=_strtonum ;; esac
MAVERICKS_DEVIATIONS_ROOT="$REPO_ROOT" MAVERICKS_ALLOW_ARCHS="$ARCHS" MAVERICKS_REQUIRE_DEFINED_SYMBOLS="$req" \
  sh "$SHIPYARD_SCRIPTS/assert_binary_compatible.sh" "$T/bin/mandoc"
MAVERICKS_DEVIATIONS_ROOT="$REPO_ROOT" MAVERICKS_ALLOW_ARCHS="$ARCHS" \
  sh "$SHIPYARD_SCRIPTS/assert_binary_compatible.sh" "$T/bin/demandoc" "$T/bin/soelim"
