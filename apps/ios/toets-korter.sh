#!/bin/sh
# "Maak het korter" herschrijft het vorige antwoord echt korter (Gedeeld/Korter.swift, 15 nov 2026).
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-korter.swift Gedeeld/Korter.swift Gedeeld/Talen.swift -o .toets/toets-korter
./.toets/toets-korter
