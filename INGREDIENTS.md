# Build ingredients

Everything baked into the shipped `mandoc` `.pkg` and archives, where it is pinned, and how a change reaches
a release. The *own upstream* is mandoc, from mandoc.bsd.lv; an ingredient is anything else it is built with.

| Ingredient | Pinned in | Renovate | On a bump |
|---|---|---|---|
| mandoc source (own upstream) | `UPSTREAM_VERSION`, with the release tarball's URL in `components/mandoc/url` and its SHA-256 in `components/mandoc/sha256` | ✅ a custom datasource reads the tarball names on `https://mandoc.bsd.lv/snapshots/`; the PR says how to move `components/mandoc/sha256` | cuts `<ver>-mavericks.1` |
| clang22 (compiler, linker, Mach-O tools; Recaulk's `strtonum` for the x86_64 slice, through its `clang.cfg`; builds the updater too) | `components/clang22/version` | ✅ `github-releases` on `Mavergreen/clang-22`, `-mavericks.N` versioning | repackage → `-mavericks.(N+1)` |
| MacOSX10.9 and MacOSX11.3 SDKs | shipyard `fetch_sdk.sh` (pinned by hash) | ✅ moves with shipyard `@v1` | moving tag |
| Sparkle (embedded in `mandoc-updater.app`) | shipyard `fetch_sparkle_framework.sh` (pinned by hash) | ✅ moves with shipyard `@v1` | moving tag |
| Linux build image: ubuntu 26.04's gcc, glibc, zlib and make (build every slice; the Linux archive links its glibc and zlib) | `release.yml`'s `build` job `container:`, `ubuntu:26.04` pinned by digest; `build-info-linux-x86_64.txt` records `build-image`, `build-cc` and `glibc-needed` | ✅ Renovate's github-actions manager tracks the image and its digest | a new image rebuilds and retests every slice; it ships with the next release |

## mandoc source verification

mandoc's release tarball, `mandoc-<UPSTREAM_VERSION>.tar.gz` from `components/mandoc/url`, verified by
`build/fetch-mandoc.sh` against `components/mandoc/sha256`, the file mandoc publishes beside it,
`mandoc-<UPSTREAM_VERSION>.sha256`. mandoc signs nothing, so the hash is pinned here by hand.

## Source changes

None. mandoc's `configure` compiles and runs each of its probes, which a cross build cannot do, so both
macOS slices are configured from `build/configure-answers.local`, the answers a probing `configure` gives
on Mac OS X 10.9 with clang22. `build/build-slice.sh` refuses a slice whose `configure` still probes; on
10.9 it also runs the probing `configure` and refuses a `config.h` that differs. 10.9 lacks `strtonum`,
which Recaulk supplies through clang22's `clang.cfg`; the 11.3 SDK has it.

## Build

`build/build.sh` builds the x86_64 (10.9) and arm64 (11.0) slices with clang22 on any host and merges
them with `lipo-merge-tree.sh`; `build/package.sh` makes the standalone archive, derives the pkg from it
and builds the updater; `build/build-slice.sh --arch linux` and `build/package-linux.sh` make the Linux
archive with the build image's own gcc.

No upstream release notes per version: mandoc keeps one `NEWS` file, newest release first.

## Declared state

- upstream: UPSTREAM_VERSION
- clang22: components/clang22/version

## Versioning

- port

## Trust

- trust: none: manual formatter; no TLS

## Conformance deviations

- arm64:usr/local/mavergreen/mandoc/bin/*: developers and CI on Apple Silicon run it to lint Mavericks products' manual pages
- macos-runner:release.yml:modern-smoke: runs the arm64 slice on Apple Silicon, which no Linux runner can; it leaves when an arm64 Mach-O can be launched off a Mac
- pin:components/mandoc/*: the upstream tarball's URL and SHA-256 move with UPSTREAM_VERSION, in the same Renovate PR
