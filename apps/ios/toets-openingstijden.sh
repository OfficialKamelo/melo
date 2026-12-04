#!/bin/sh
# Toetst Gedeeld/Openingstijden.swift (openingstijden zoals Google, 7 nov). Op de Mac, zonder netwerk; voorbeelden in toets-openingstijden/.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-openingstijden.swift Gedeeld/Openingstijden.swift Gedeeld/Talen.swift -o build/toets/toets-openingstijden
./build/toets/toets-openingstijden -AppleLanguages "(nl)"
