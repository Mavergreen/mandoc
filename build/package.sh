#!/bin/sh
# platform: host-agnostic
#   usage: package.sh TREE VERSION DIST     makes, from a build.sh tree, DIST/mandoc-VERSION-macos-ARCH.tar.gz (the
#          standalone archive; ARCH universal, or x86_64 for a 10.9-only tree) and derives from it
#          DIST/mandoc-VERSION.pkg, rooted at /usr/local/mavergreen/mandoc with its Sparkle updater, and
#          DIST/build-info-macos.txt; prints the pkg. An x86_64-only tree makes mandoc-VERSION-x86_64-dev.pkg,
#          never published. MANDOC_UPDATER_APP names a built mandoc-updater.app to package instead of building one.
set -eu
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$REPO_ROOT/build/versions.sh"
. "$REPO_ROOT/build/msc.sh"
usage="usage: package.sh TREE VERSION DIST"
T="${1:?$usage}"; VER="${2:?$usage}"; DIST="${3:?$usage}"
case "$VER" in "$MANDOC_VERSION"-mavericks.[0-9]*) ;; *) echo "package: version '$VER' is not $MANDOC_VERSION-mavericks.N" >&2; exit 2 ;; esac
[ -x "$T/bin/mandoc" ] || { echo "package: no $T/bin/mandoc -- run build/build.sh first" >&2; exit 1; }
# platform: without it, tar and cp on a Mac carry AppleDouble ._ files and extended attributes into the payload
COPYFILE_DISABLE=1; export COPYFILE_DISABLE
CL="$(sh "$REPO_ROOT/build/fetch-clang22.sh")"
LIPO="$CL/bin/llvm-lipo"; OTOOL="$CL/bin/llvm-otool"; NM="$CL/bin/llvm-nm"; STRINGS="$CL/bin/llvm-strings"
export LIPO OTOOL NM STRINGS
archs="$("$LIPO" -info "$T/bin/mandoc" | sed -n 's/.*: //p' | xargs)"
case "$archs" in
  "x86_64 arm64") host=x86_64,arm64; arch=universal; suffix= ;;
  x86_64) host=x86_64; arch=x86_64; suffix=-x86_64-dev ;;
  *) echo "package: $T/bin/mandoc is '$archs'; a pkg needs x86_64, with or without arm64" >&2; exit 1 ;;
esac
sh "$REPO_ROOT/build/compat-gate.sh" "$T" "$archs" >&2
mkdir -p "$DIST"; DIST="$(cd "$DIST" && pwd)"
rm -f "$DIST/$SHORT"-*.pkg "$DIST/$SHORT"-*-macos-*.tar.gz "$DIST/build-info-macos.txt"

ar="$WORK/archive-root"; pr="$WORK/pkgroot"; scr="$WORK/pkg-scripts"; comp="$WORK/$SHORT-component.pkg"
rm -rf "$ar" "$pr" "$scr" "$comp"
mkdir -p "$ar$(dirname "$PREFIX")"
cp -pR "$T" "$ar$PREFIX"
archive="$DIST/$SHORT-$VER-macos-$arch.tar.gz"
sh "$SHIPYARD_SCRIPTS/stage_standalone.sh" "$ar" "$SHORT" "$VER" "$arch" "$archive" >&2
sh "$SHIPYARD_SCRIPTS/stage_pkg_from_archive.sh" --repo "$REPO_ROOT" "$archive" \
  "$REPO_ROOT/packaging/$SHORT.standalone-bundled" "$pr" >&2

if [ -n "${MANDOC_UPDATER_APP:-}" ]; then
  app="$MANDOC_UPDATER_APP"
else
  set -- --arch x86_64
  [ "$arch" = x86_64 ] || set -- "$@" --arch arm64
  app="$(sh "$SHIPYARD_SCRIPTS/build_updater.sh" --product "$SHORT" --display-name "Mavericks mandoc" \
    --confirm-title "Update mandoc for Mavericks?" \
    --confirm-body "A newer mandoc for Mavericks is ready to install." \
    --pubkey "$REPO_ROOT/updater/ed25519_key.pub" --version "$VER" --clang22-pin "$REPO_ROOT/components/clang22" \
    "$@" --generic-icon --out-dir "$WORK/updater")"
fi
[ -x "$app/Contents/MacOS/$SHORT-updater" ] || { echo "package: $app has no executable Contents/MacOS/$SHORT-updater" >&2; exit 1; }
uarchs="$("$LIPO" -info "$app/Contents/MacOS/$SHORT-updater" | sed -n 's/.*: //p' | xargs)"
[ "$uarchs" = "$archs" ] || { echo "package: the updater is '$uarchs' but bin/mandoc is '$archs'" >&2; exit 1; }

# spec: README.md "What it installs" -- the OS has its own man, apropos, whatis, makewhatis and soelim, so the
#       family's PATH and MANPATH get mandoc and demandoc, their manuals and the language manuals alone
sh "$SHIPYARD_SCRIPTS/stage_product.sh" --stage "$pr" --product "$SHORT" --name "mandoc for Mavericks" \
  --version "$VER" --scripts-out "$scr" --updater-app "$app" --slim-host 'bin/*' \
  --exclude bin/man --exclude bin/apropos --exclude bin/whatis --exclude bin/soelim --exclude sbin/makewhatis \
  --exclude share/man/man1/man.1 --exclude share/man/man1/apropos.1 --exclude share/man/man1/whatis.1 \
  --exclude share/man/man1/soelim.1 --exclude share/man/man5/man.conf.5 --exclude share/man/man5/mandoc.db.5 \
  --exclude share/man/man8/makewhatis.8
sh "$SHIPYARD_SCRIPTS/build_component_pkg.sh" --root "$pr" --identifier "$IDENTIFIER" --version "$VER" \
  --install-location / --scripts "$scr" --out "$comp" >/dev/null
pkg="$DIST/$SHORT-$VER$suffix.pkg"
sh "$SHIPYARD_SCRIPTS/set_install_floor.sh" --identifier "$IDENTIFIER" --title "mandoc for Mavericks $VER" \
  --component "$comp" --out "$pkg" --min-os 10.9.5 --host-arch "$host" --require-scripts >/dev/null
rm -f "$comp"
sh "$SHIPYARD_SCRIPTS/build-info.sh" "$DIST/build-info-macos.txt" variant=macos arch="$host" prefix="$PREFIX" \
  pkg="$(basename "$pkg")" identifier="$IDENTIFIER" mandoc="$MANDOC_VERSION" clang22="$CLANG22_VERSION"
echo "$pkg"
