#!/bin/sh
# De waakhond: Melo blijft nooit eindeloos op "Melo denkt na…" staan (bug 10 nov, toets-waakhond.swift). ~1 minuut.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -D TOETS -O -D MELO_TOETS -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-waakhond.swift $(sh toets-lijst.sh) -o .toets/toets-waakhond
./.toets/toets-waakhond
