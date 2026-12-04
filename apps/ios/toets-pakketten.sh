#!/bin/sh
# Toetst trackcodes herkennen (App/PakketCodes.swift) op de Mac zelf: geen simulator, geen netwerk.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
xcrun swiftc -O -parse-as-library toets-pakketten.swift App/PakketCodes.swift -o build/toets/toets-pakketten
./build/toets/toets-pakketten
