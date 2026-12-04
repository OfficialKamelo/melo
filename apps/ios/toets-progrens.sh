#!/bin/sh
# Toets voor ProGrens.swift (toets-progrens.swift). Een gewoon Mac-programma, eigen UserDefaults-domein.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
xcrun swiftc -parse-as-library -module-name ToetsProGrens toets-progrens.swift Gedeeld/ProGrens.swift Gedeeld/Talen.swift -o build/toets/toets-progrens
./build/toets/toets-progrens -AppleLanguages "(${TAAL:-nl})"
