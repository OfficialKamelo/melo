#!/bin/sh
# Toets: Mijn mappen en geheime bestanden (28 nov 2026). Tijdelijke map en index, geen inbedder, zonder venster.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
L=$(sh toets-lijst.sh MijnMappen.swift)
nice -n 15 swiftc -D TOETS -Onone -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-mijnmappen-geheim.swift $L -o .toets/toets-mijnmappen-geheim
TZ=Europe/Amsterdam MELO_ZONDER_VENSTER=1 ./.toets/toets-mijnmappen-geheim -AppleLanguages "(nl)"
