#!/bin/sh
# Toets van Uitgang.swift (28 nov 2026). Zonder venster, netwerk of model; het logboek in een eigen UserDefaults-suite.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
nice -n 15 swiftc -Onone -parse-as-library -D TOETS -target arm64-apple-macos26.0 toets-uitgang.swift Uitgang.swift Herkomst.swift Oplichting.swift Poort.swift Startpoort.swift JouwRegels.swift Talen.swift -o .toets/toets-uitgang
MELO_ZONDER_VENSTER=1 ./.toets/toets-uitgang -AppleLanguages "(nl)"
