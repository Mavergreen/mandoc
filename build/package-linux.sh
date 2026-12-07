#!/bin/sh
# platform: host-agnostic -- runs where the linux slice was built, with GNU tar
#   usage: package-linux.sh TREE VERSION DIST     wraps a build-slice.sh --arch linux tree into
#          DIST/mandoc-VERSION-linux-x86_64.tar.gz, the tree under opt/mavergreen/mandoc/ as shipyard's
#          install@v1 products: requires, entries sorted, owned by
#          0:0 and stamped at source-date-epoch.sh's time, gzipped without a name or time; writes
#          DIST/build-info-linux-x86_64.txt; prints the archive
set -eu
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$REPO_ROOT/build/versions.sh"
. "$REPO_ROOT/build/msc.sh"
usage="usage: package-linux.sh TREE VERSION DIST"
T="${1:?$usage}"; VER="${2:?$usage}"; DIST="${3:?$usage}"
case "$VER" in "$MANDOC_VERSION"-mavericks.[0-9]*) ;; *) echo "package-linux: version '$VER' is not $MANDOC_VERSION-mavericks.N" >&2; exit 2 ;; esac
[ -x "$T/bin/mandoc" ] || { echo "package-linux: no $T/bin/mandoc -- run build/build-slice.sh --arch linux first" >&2; exit 1; }
head -c 4 "$T/bin/mandoc" | od -An -c | grep -q 'E   L   F' || { echo "package-linux: $T/bin/mandoc is not an ELF executable" >&2; exit 1; }
epoch="${SOURCE_DATE_EPOCH:-$(MAVERICKS_ROOT="$REPO_ROOT" sh "$SHIPYARD_SCRIPTS/source-date-epoch.sh")}"
mkdir -p "$DIST"; DIST="$(cd "$DIST" && pwd)"
out="$DIST/$SHORT-$VER-linux-x86_64.tar.gz"
s="$WORK/linux-archive"; rm -rf "$s"; mkdir -p "$s"
mkdir -p "$s/opt/mavergreen"
cp -pR "$T" "$s/opt/mavergreen/$SHORT"
tar --sort=name --owner=0 --group=0 --numeric-owner --mtime="@$epoch" -C "$s" -cf "$s.tar" opt
gzip -9n < "$s.tar" > "$out.part"
mv "$out.part" "$out"
rm -rf "$s" "$s.tar"
glibc="$(objdump -T "$T/bin/mandoc" | sed -n 's/.*GLIBC_\([0-9.]*\).*/\1/p' | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)"
[ -n "$glibc" ] || { echo "package-linux: $T/bin/mandoc names no GLIBC_ symbol version" >&2; exit 1; }
sh "$SHIPYARD_SCRIPTS/build-info.sh" "$DIST/build-info-linux-x86_64.txt" variant=linux-x86_64 arch=x86_64 \
  mandoc="$MANDOC_VERSION" glibc-needed="$glibc" \
  build-image="$(. /etc/os-release && echo "$PRETTY_NAME")" build-cc="$(${CC:-cc} --version | sed -n 1p)"
echo "$out"
