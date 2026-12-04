#!/bin/sh
# Toetst Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift (reizen en reserveringen klaarzetten, 7 nov). Op de Mac, zonder netwerk en zonder model.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-reizen.swift Gedeeld/Reizen.swift Gedeeld/Talen.swift -o build/toets/toets-reizen
./build/toets/toets-reizen -AppleLanguages "(nl)"
