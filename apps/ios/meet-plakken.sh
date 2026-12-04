#!/bin/sh
# Meet het werk op de hoofddraad per wijziging van het invoerveld (meet-plakken.swift), -O zoals Release, in een simulator.
# Gebruik een eigen simulator: SIM=<udid> sh meet-plakken.sh. Zonder netwerk, model of agenda; schrijft niets.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
xcrun --sdk iphonesimulator swiftc -O -parse-as-library -target arm64-apple-ios26.0-simulator \
  meet-plakken.swift Gedeeld/Veldinvoer.swift Gedeeld/Invoerrust.swift App/Wekker.swift \
  Gedeeld/Beweging.swift App/Vorm.swift App/VormStand.swift App/Ruimte.swift Gedeeld/HerinnerGesprek.swift Gedeeld/Voorvraag.swift App/Bestaand.swift App/Plannen.swift Gedeeld/AgendaKiezer.swift Gedeeld/BronZin.swift Gedeeld/Herkomst.swift App/Proef.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Modelgrens.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/KaartTaal.swift Gedeeld/MeloGezicht.swift Gedeeld/Kennis.swift Gedeeld/Schrijfstijl.swift Gedeeld/Notitie.swift Gedeeld/Gespreksvorm.swift Gedeeld/Beeld.swift Gedeeld/Rekenen.swift Gedeeld/Tekstgrootte.swift Gedeeld/Bronsteun.swift Gedeeld/Hulplijn.swift Gedeeld/Betalen.swift Gedeeld/Betaaldag.swift Gedeeld/Keurder.swift Gedeeld/Buitenschoon.swift Gedeeld/Geheimfilter.swift \
  -o build/toets/meet-plakken
SIMCTL_CHILD_MELO_TALEN="$(pwd)/Talen" xcrun simctl spawn ${SIM:-booted} "$(pwd)/build/toets/meet-plakken" -AppleLanguages "(nl)"
