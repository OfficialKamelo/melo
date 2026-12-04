#!/bin/sh
# Toetst de tools agenda en plan (Plannen.swift) met de echte AI van Apple op deze Mac. Schrijft niets in je agenda. ~1 minuut.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -D TOETS -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-plannen.swift $(sh toets-lijst.sh) -o .toets/toets-plannen
./.toets/toets-plannen
