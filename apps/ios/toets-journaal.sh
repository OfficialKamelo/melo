#!/bin/sh
# Het journaal van de toets van 1000 (-opruimen, 14 nov, Gedeeld/Proefjournaal.swift): maken, weghalen, nakijken, terugzetten.
# Op deze Mac, zonder iPhone. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -D DEBUG -parse-as-library -target arm64-apple-macos26.0 toets-journaal.swift Gedeeld/Proefjournaal.swift -o build/toets/toets-journaal
./build/toets/toets-journaal
