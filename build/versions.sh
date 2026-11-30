# platform: host-agnostic
#   usage: . build/versions.sh     names, paths and pins every build script uses; sets REPO_ROOT when unset
: "${REPO_ROOT:=$(cd "$(dirname "$0")/.." && pwd)}"
MANDOC_VERSION="$(tr -d ' \t\n' < "$REPO_ROOT/UPSTREAM_VERSION")"
CLANG22_VERSION="$(tr -d ' \t\n' < "$REPO_ROOT/components/clang22/version")"
# spec: SKILL.md "Build OUT of the source tree" -- a checkout may live on NFS
WORK="${MAVERICKS_BUILD_ROOT:-${TMPDIR:-/tmp}/mm-build}/mavergreen-mandoc"
PREFIX=/usr/local/mavergreen/mandoc
SHORT=mandoc
IDENTIFIER=dev.mavergreen.mandoc
export REPO_ROOT MANDOC_VERSION CLANG22_VERSION WORK PREFIX SHORT IDENTIFIER
