#!/bin/sh
# Toetst Doelen (Doelen.swift): herkennen in het gesprek, categorie, gelijk doel eerst, plan, check-in, reeks, bewaren.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-doelen.swift Doelen.swift MuseOpslag.swift -o .toets/toets-doelen
./.toets/toets-doelen
