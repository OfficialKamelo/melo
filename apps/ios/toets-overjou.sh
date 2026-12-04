#!/bin/sh
# Toetst Over jou-vragen die de app zelf beantwoordt (8 nov): herinneren, vergeten, woordvolgorde. Zonder model, op de Mac.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-overjou.swift Gedeeld/OverJouVragen.swift Gedeeld/Talen.swift -o build/toets/toets-overjou
./build/toets/toets-overjou -AppleLanguages "(nl)"
