#!/bin/sh
# Toetst Gedeeld/Vlucht.swift en Gedeeld/ProactiefRegels.swift (dagstart, regenmelding, vlucht volgen; 8 nov). Op de Mac, zonder
# netwerk en zonder model. De antwoorden van adsb.lol en Schiphol staan in toets-proactief/.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-proactief.swift Gedeeld/Vlucht.swift Gedeeld/Ochtend.swift Gedeeld/ProactiefRegels.swift Gedeeld/TreinRit.swift Gedeeld/Talen.swift -o build/toets/toets-proactief
./build/toets/toets-proactief -AppleLanguages "(nl)"
