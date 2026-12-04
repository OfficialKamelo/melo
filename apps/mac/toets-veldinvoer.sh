#!/bin/sh
# Toets van Veldinvoer.swift (28 nov 2026): wat in het veld geplakt of van buiten neergezet is. Zonder venster.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
nice -n 15 swiftc -Onone -parse-as-library -target arm64-apple-macos26.0 toets-veldinvoer.swift Veldinvoer.swift Startpoort.swift Talen.swift -o .toets/toets-veldinvoer
MELO_ZONDER_VENSTER=1 ./.toets/toets-veldinvoer -AppleLanguages "(nl)"
