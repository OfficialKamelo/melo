#!/bin/sh
# Meet het werk op de hoofddraad per toets in het vraagveld (meet-plakken.swift), -O zoals Release. Zonder venster, netwerk,
# model of agenda; schrijft niets.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -D TOETS -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 \
  meet-plakken.swift $(sh toets-lijst.sh Invoerrust.swift PadInTekst.swift) -o .toets/meet-plakken
MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./.toets/meet-plakken -AppleLanguages "(nl)"
