#!/bin/sh
# Toetst de eigen naam voor Melo (Kennismaken.swift): standaard Melo, voorstellen, wat wel en niet kan, bewaren.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-naam.swift Kennismaken.swift Feed.swift MuseOpslag.swift -o .toets/toets-naam
./.toets/toets-naam
