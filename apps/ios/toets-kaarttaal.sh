#!/bin/sh
# Toetst of kaarten in de taal van de vraag tekenen (Gedeeld/KaartTaal.swift, 8 nov), in de iOS-simulator die nu aan staat
# (SIM=<udid> voor een andere). Zonder model. Een paar seconden. TAAL=de draait hem op een Duits toestel.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
xcrun --sdk iphonesimulator swiftc -O -parse-as-library -target arm64-apple-ios26.0-simulator \
  toets-kaarttaal.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/Betalen.swift Gedeeld/Betaaldag.swift App/Ruimte.swift Gedeeld/Beweging.swift App/Vorm.swift Gedeeld/HerinnerGesprek.swift Gedeeld/Voorvraag.swift App/Bestaand.swift App/Plannen.swift Gedeeld/AgendaKiezer.swift Gedeeld/BronZin.swift Gedeeld/Herkomst.swift App/Proef.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Notitie.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Modelgrens.swift Gedeeld/Bronsteun.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/KaartTaal.swift Gedeeld/MeloGezicht.swift Gedeeld/Kennis.swift Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Beeld.swift Gedeeld/Rekenen.swift Gedeeld/Tekstgrootte.swift Gedeeld/Hulplijn.swift Gedeeld/Keurder.swift -o build/toets/toets-kaarttaal
SIMCTL_CHILD_MELO_TALEN="$(pwd)/Talen" xcrun simctl spawn ${SIM:-booted} "$(pwd)/build/toets/toets-kaarttaal" -AppleLanguages "(${TAAL:-nl})"
