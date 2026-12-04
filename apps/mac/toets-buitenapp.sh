#!/bin/sh
# Melo buiten de app (2 dec 2026, BuitenDeApp.swift): Opdrachten, Siri, Diensten, de sneltoets ⌃⌥M en Fn-dicteren krijgen
# dezelfde opbouw als de chat; plannen meteen, de rest eerst ja; kort antwoord zonder markdown; lang werk via een melding.
# Geschreven vóór de code (docs/testen/TOETS-EERST.md). Zonder venster, netwerk, model of app. Bouwt met de gedeelde lijst
# (toets-lijst.sh). Willekeur: WILLEKEUR_ZAAD=<zaad> herhaalt een fout, WILLEKEUR_AANTAL=<n> draait langer.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
L=$(sh toets-lijst.sh Termijnen.swift Taakmotor.swift Willekeur.swift BuitenDeApp.swift)
nice -n 15 swiftc -Onone -parse-as-library -D TOETS -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-buitenapp.swift $L -o .toets/toets-buitenapp
TZ=Europe/Amsterdam MELO_ZONDER_VENSTER=1 ./.toets/toets-buitenapp -AppleLanguages "(nl)"
