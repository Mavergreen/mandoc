#!/bin/sh
# platform: host-agnostic
#   usage: fetch-mandoc.sh DEST     prints DEST/mandoc-<UPSTREAM_VERSION>, a fresh extraction of the release
#          tarball at components/mandoc/url, verified against components/mandoc/sha256, the line mandoc
#          publishes as mandoc-<version>.sha256 ("SHA256 (<tarball>) = <sha256>");
#          the tarball is cached in $WORK/cache. Exit 1 on a failed download or a mismatch, 2 when the sha256
#          pin names another version's tarball.
set -eu
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$REPO_ROOT/build/versions.sh"
. "$REPO_ROOT/build/msc.sh"
. "$SHIPYARD_SCRIPTS/mavericks_fetch.sh"
DEST="${1:?usage: fetch-mandoc.sh DEST}"
tarball="mandoc-$MANDOC_VERSION.tar.gz"
base="$(tr -d ' \t\n' < "$REPO_ROOT/components/mandoc/url")"
set -- $(cat "$REPO_ROOT/components/mandoc/sha256")
[ "$#" -eq 4 ] && [ "$1" = SHA256 ] && [ "$2" = "($tarball)" ] && [ "$3" = = ] || {
  echo "fetch-mandoc: components/mandoc/sha256 is not the SHA256 line for $tarball (UPSTREAM_VERSION is $MANDOC_VERSION);" >&2
  echo "    put ${base}mandoc-$MANDOC_VERSION.sha256 there" >&2
  exit 2
}
sha="$4"
mkdir -p "$WORK/cache"
shipyard_fetch_verified "$base$tarball" "$sha" "$WORK/cache" "$tarball" \
  || { echo "fetch-mandoc: $base$tarball did not verify against components/mandoc/sha256" >&2; exit 1; }
rm -rf "$DEST/mandoc-$MANDOC_VERSION"
mkdir -p "$DEST"
tar -xzf "$WORK/cache/$tarball" -C "$DEST"
[ -x "$DEST/mandoc-$MANDOC_VERSION/configure" ] || { echo "fetch-mandoc: $tarball holds no mandoc-$MANDOC_VERSION/configure" >&2; exit 1; }
echo "$DEST/mandoc-$MANDOC_VERSION"
