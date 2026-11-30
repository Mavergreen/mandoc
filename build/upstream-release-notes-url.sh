#!/bin/sh
# platform: host-agnostic
#   usage: upstream-release-notes-url.sh <upstream-version>     prints mandoc's release notes URL
# platform: mandoc publishes one NEWS file, newest release first, with no per-version anchor
set -eu
: "${1:?usage: upstream-release-notes-url.sh <upstream-version>}"
printf 'https://mandoc.bsd.lv/NEWS\n'
