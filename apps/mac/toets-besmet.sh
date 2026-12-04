#!/bin/sh
# Toets van een besmet gesprek (28 nov 2026). Bouwt met de gedeelde lijst (de echte Chat en BewaardGesprek). Zonder venster.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
L=$(sh toets-lijst.sh)
nice -n 15 swiftc -Onone -parse-as-library -D TOETS -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-besmet.swift $L -o .toets/toets-besmet
TZ=Europe/Amsterdam MELO_ZONDER_VENSTER=1 ./.toets/toets-besmet -AppleLanguages "(nl)"
