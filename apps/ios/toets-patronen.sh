#!/bin/sh
# Patronen (18 nov 2026, Gedeeld/Patronen.swift): soorten, routines, voorstel en de regels. Zonder toestel, een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-patronen.swift Gedeeld/Patronen.swift Gedeeld/Talen.swift -o build/toets/toets-patronen
./build/toets/toets-patronen -AppleLanguages "(nl)"
