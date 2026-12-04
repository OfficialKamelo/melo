#!/bin/sh
# Toets: lange tekst plakken, met de typkaart (VormStand in App/Vorm.swift) erbij (2 dec 2026; toets-plakken.swift +
# toets-plakken-vorm.swift, -D MET_VORM, -O). In een EIGEN simulator: SIM=<udid> sh toets-plakken-vorm.sh (xcrun simctl create),
# niet die van een andere klus. Zonder model, netwerk of agenda; schrijft niets. Exit ≠ 0 bij een fout of als hij niet bouwt.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
xcrun --sdk iphonesimulator swiftc -D MET_VORM -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-ios26.0-simulator \
  toets-plakken.swift toets-plakken-vorm.swift Willekeur.swift Gedeeld/Invoerrust.swift Gedeeld/Veldinvoer.swift \
  Gedeeld/Beweging.swift App/Vorm.swift App/VormStand.swift App/Ruimte.swift Gedeeld/HerinnerGesprek.swift Gedeeld/Voorvraag.swift App/Bestaand.swift App/Plannen.swift Gedeeld/AgendaKiezer.swift Gedeeld/BronZin.swift Gedeeld/Herkomst.swift App/Proef.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Modelgrens.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/KaartTaal.swift Gedeeld/MeloGezicht.swift Gedeeld/Kennis.swift Gedeeld/Schrijfstijl.swift Gedeeld/Notitie.swift Gedeeld/Gespreksvorm.swift Gedeeld/Beeld.swift Gedeeld/Rekenen.swift Gedeeld/Tekstgrootte.swift Gedeeld/Bronsteun.swift Gedeeld/Hulplijn.swift Gedeeld/Betalen.swift Gedeeld/Betaaldag.swift Gedeeld/Keurder.swift Gedeeld/Buitenschoon.swift Gedeeld/Geheimfilter.swift \
  -o build/toets/toets-plakken-vorm
SIMCTL_CHILD_MELO_TALEN="$(pwd)/Talen" SIMCTL_CHILD_TZ=Europe/Amsterdam xcrun simctl spawn ${SIM:-booted} "$(pwd)/build/toets/toets-plakken-vorm" -AppleLanguages "(${TAAL:-nl})"
