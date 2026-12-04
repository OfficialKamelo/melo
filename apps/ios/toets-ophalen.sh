#!/bin/sh
# Toetst Over jou dat feiten ophaalt (Ophalen.swift): BM25, RRF, verval. Zonder model.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-ophalen.swift App/Vervangen.swift App/Ophalen.swift Gedeeld/Talen.swift -o build/toets/toets-ophalen
./build/toets/toets-ophalen
