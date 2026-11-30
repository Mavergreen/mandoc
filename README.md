# mandoc for Mavericks

**This README has not been read or edited by a human yet.** Until it has, this project cannot cut
its first release.

[mandoc](https://mandoc.bsd.lv/), the manual page formatter and linter, for Mac OS X 10.9 Mavericks.
The pkg is universal, so the same `mandoc -T lint` runs on Apple Silicon, where developers and CI check
the manual pages Mavericks products ship. A Linux build is published beside it.

## Install

Download `mandoc-<version>.pkg` from the [latest release](https://github.com/Mavergreen/mandoc/releases/latest)
and open it. It installs under `/usr/local/mavergreen/mandoc`, puts `mandoc` and `demandoc` on every login
shell's `PATH` and their manuals on `MANPATH`, and keeps itself current with a Sparkle updater.

On Linux, unpack `mandoc-<version>-linux-x86_64.tar.gz` anywhere and run `mandoc-<version>/bin/mandoc`.

## Usage

```sh
mandoc -T lint mytool.1          # report problems; exits 0 when there are none
mandoc -T utf8 mytool.1 | less   # read it
```

`mandoc(1)`, `mdoc(7)` and `man(7)` are the manuals.

## What it installs

Everything `make install` lays down: `bin/mandoc`, `bin/demandoc`, `bin/soelim`, `bin/man`, `bin/apropos`,
`bin/whatis` and `sbin/makewhatis` (the last four links to `mandoc`), and their manuals and the roff
language manuals under `share/man`. The OS already has `man`, `apropos`, `whatis`, `makewhatis` and
`soelim`, so the family's `PATH` and `MANPATH` get `mandoc`, `demandoc`, their manuals and the language
manuals alone; the rest stay under `/usr/local/mavergreen/mandoc` for whoever calls them by path.

## Building

On any host with shipyard installed:

```sh
sh build/build.sh "$TMPDIR/mandoc-tree"
sh build/package.sh "$TMPDIR/mandoc-tree" 1.14.6-mavericks.1 dist
```

`INGREDIENTS.md` lists what the build is made of and how each piece is pinned.
