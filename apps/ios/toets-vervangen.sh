#!/bin/sh
# Toetst Over jou dat verouderde feiten vervangt (14 nov, App/Vervangen.swift): regels, vector-drempel, verval. Zonder model, op de Mac.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-vervangen.swift App/Vervangen.swift Gedeeld/Talen.swift -o build/toets/toets-vervangen
./build/toets/toets-vervangen
