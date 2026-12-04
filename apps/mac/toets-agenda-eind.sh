#!/bin/sh
# Agenda van begin tot eind (17 nov 2026): lezen, maken, verplaatsen, geen dubbele, twee kandidaten, annuleer, geen toegang.
# De echte takenmotor met nagebootste modellen en een nep-agenda; raakt je agenda nooit. Ongeveer 2 minuten bouwen.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
L=$(sh toets-lijst.sh)
swiftc -D TOETS -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-agenda-eind.swift Termijnen.swift Taakmotor.swift $L -o .toets/toets-agenda-eind
TZ=Europe/Amsterdam MELO_TOETS=1 ./.toets/toets-agenda-eind -AppleLanguages "(nl)"
