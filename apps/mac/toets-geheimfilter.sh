#!/bin/sh
# Toets van Geheimfilter.swift (28 nov 2026): verzonnen bestanden in een tijdelijke map. Zonder venster.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
nice -n 15 swiftc -Onone -parse-as-library -target arm64-apple-macos26.0 toets-geheimfilter.swift Geheimfilter.swift Talen.swift -o .toets/toets-geheimfilter
MELO_ZONDER_VENSTER=1 ./.toets/toets-geheimfilter -AppleLanguages "(nl)"
