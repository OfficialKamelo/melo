#!/bin/sh
# Toets van Rekeningcheck.swift en Dringend (28 nov 2026). Zonder venster; opslag in het geheugen.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
nice -n 15 swiftc -Onone -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-rekeningcheck.swift Rekeningcheck.swift Dringend.swift Betalen.swift Herkomst.swift Talen.swift -o .toets/toets-rekeningcheck
TZ=Europe/Amsterdam MELO_ZONDER_VENSTER=1 ./.toets/toets-rekeningcheck -AppleLanguages "(nl)"
