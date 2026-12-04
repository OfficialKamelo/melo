#!/bin/sh
# Automatiseren (29 nov 2026, Gedeeld/Automatiseren.swift): klus herkennen, voorstel na 3 dagen, Ja, Nee en Zet terug.
# Zonder toestel, een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-automatiseren.swift Gedeeld/Automatiseren.swift Gedeeld/Patronen.swift Gedeeld/Talen.swift -o build/toets/toets-automatiseren
./build/toets/toets-automatiseren -AppleLanguages "(nl)"
