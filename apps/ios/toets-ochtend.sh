#!/bin/sh
# Toetst Je ochtend (18 nov 2026): Gedeeld/Ochtend.swift en de melding met mail en pakketten (Gedeeld/ProactiefRegels.swift).
# Op de Mac, zonder netwerk, zonder model, zonder echte agenda of instellingen. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-ochtend.swift Gedeeld/Ochtend.swift Gedeeld/Vlucht.swift Gedeeld/ProactiefRegels.swift Gedeeld/TreinRit.swift Gedeeld/Talen.swift -o build/toets/toets-ochtend
./build/toets/toets-ochtend -AppleLanguages "(nl)"
