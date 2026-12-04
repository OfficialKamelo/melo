#!/bin/sh
# Melo buiten de app (2 dec 2026, Gedeeld/BuitenDeApp.swift): Opdrachten, Actieknop, Siri, widget, Diensten, sneltoets,
# dicteren en Watch krijgen dezelfde opbouw als de chat; plannen meteen, de rest eerst ja; kort antwoord zonder markdown; lang
# werk via een melding. Geschreven vóór de code (docs/testen/TOETS-EERST.md). Op deze Mac, zonder netwerk, model of app.
# Willekeur: WILLEKEUR_ZAAD=<zaad> herhaalt een fout, WILLEKEUR_AANTAL=<n> draait langer.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -Onone -D TOETS -D ZONDER_MOTOR -parse-as-library -target arm64-apple-macos26.0 toets-buitenapp.swift Willekeur.swift Gedeeld/BuitenDeApp.swift \
  Gedeeld/Startpoort.swift Gedeeld/Intentpoort.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Keurder.swift Gedeeld/Buitenschoon.swift \
  Gedeeld/Geheimfilter.swift Gedeeld/Herkomst.swift Gedeeld/JouwRegels.swift Gedeeld/Talen.swift Gedeeld/Oplichting.swift -o build/toets/toets-buitenapp
TZ=Europe/Amsterdam MELO_ZONDER_VENSTER=1 ./build/toets/toets-buitenapp -AppleLanguages "(nl)"
