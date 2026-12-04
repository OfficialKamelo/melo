#!/bin/sh
# Toets rekeningcheck (28 nov 2026, gelijk aan melo-mac veilig-mac). Zonder venster, netwerk, model, mail, agenda of sleutelhanger.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
nice -n 15 swiftc -Onone -parse-as-library  -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-rekeningcheck.swift Gedeeld/Rekeningcheck.swift Gedeeld/Dringend.swift Gedeeld/Betalen.swift Gedeeld/Herkomst.swift Gedeeld/Talen.swift -o .toets/toets-rekeningcheck
TZ=Europe/Amsterdam MELO_ZONDER_VENSTER=1 ./.toets/toets-rekeningcheck -AppleLanguages "(nl)"
