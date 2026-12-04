#!/bin/sh
# Toetst Download je gegevens (Gegevensexport.swift): de bestanden in de zip, namen, Markdown, een echte zip.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-gegevens.swift Gegevensexport.swift Doelen.swift Geschiedenis.swift MuseOpslag.swift -o .toets/toets-gegevens
./.toets/toets-gegevens
