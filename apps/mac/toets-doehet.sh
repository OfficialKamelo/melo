#!/bin/sh
# Toetst DoeHetWereld.swift (15 nov 2026): elke schrijfactie van de takenmotor op de Mac eerst "Doe het", zoals op de iPhone.
# Alleen een nep-wereld in het geheugen: raakt Agenda, Herinneringen, Notities en Contacten nooit aan. Start geen app.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
# De bestanden van toets-waakhond.sh (Taakmotor.swift heeft de helft van de app nodig).
L=$(sh toets-lijst.sh)
swiftc -O -D MELO_TOETS -D TOETS -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-doehet.swift DoeHetWereld.swift Termijnen.swift Taakmotor.swift $L -o .toets/toets-doehet
TZ=Europe/Amsterdam ./.toets/toets-doehet -AppleLanguages "(nl)"
