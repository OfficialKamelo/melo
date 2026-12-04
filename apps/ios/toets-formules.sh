#!/bin/sh
# Toetst Formule.zit/plat (App/Formules.swift, 10 nov) in de simulator: SIM=<udid> sh toets-formules.sh
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
xcrun --sdk iphonesimulator swiftc -O -parse-as-library -target arm64-apple-ios26.0-simulator toets-formules.swift App/Formules.swift Gedeeld/Talen.swift -o build/toets/toets-formules
SIMCTL_CHILD_MELO_TALEN="$(pwd)/Talen" xcrun simctl spawn ${SIM:-booted} "$(pwd)/build/toets/toets-formules" -AppleLanguages "(${TAAL:-nl})"
