#!/bin/sh
# Toetst zoeken in gesprekken (GesprekZoeken.swift): lege vraag, geen treffer, accenten, hoofdletters, stukje rond de vondst.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-zoekgesprekken.swift GesprekZoeken.swift -o .toets/toets-zoekgesprekken
./.toets/toets-zoekgesprekken
