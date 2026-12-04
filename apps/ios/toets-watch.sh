#!/bin/sh
# Toetst Melo op de Watch (Gedeeld/WatchBericht.swift en Vorm.swift), in de iOS-simulator die nu aan staat. Zonder model, schrijft
# niets in een agenda. Een paar seconden. Gebruik een eigen simulator (xcrun simctl create), niet die van een andere klus.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
xcrun --sdk iphonesimulator swiftc -O -parse-as-library -target arm64-apple-ios26.0-simulator \
  toets-watch.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/Betalen.swift App/Ruimte.swift Gedeeld/Betaaldag.swift Gedeeld/WatchBericht.swift Gedeeld/Beweging.swift App/Vorm.swift Gedeeld/HerinnerGesprek.swift Gedeeld/Voorvraag.swift App/Bestaand.swift App/Plannen.swift Gedeeld/AgendaKiezer.swift Gedeeld/BronZin.swift Gedeeld/Herkomst.swift App/Proef.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Notitie.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Modelgrens.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/KaartTaal.swift Gedeeld/MeloGezicht.swift Gedeeld/Kennis.swift Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Beeld.swift Gedeeld/Rekenen.swift Gedeeld/Tekstgrootte.swift Gedeeld/Bronsteun.swift Gedeeld/Hulplijn.swift Gedeeld/Keurder.swift -o build/toets/toets-watch
SIMCTL_CHILD_MELO_TALEN="$(pwd)/Talen" xcrun simctl spawn ${SIM:-booted} "$(pwd)/build/toets/toets-watch" -AppleLanguages "(${TAAL:-nl})"
