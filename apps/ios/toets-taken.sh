#!/bin/sh
# Toetst Melo-taken (App/Taken.swift) met de echte AI van Apple, in de iOS-simulator die nu aan staat (die gebruikt het
# model van deze Mac). Schrijft niets in een agenda. Per taal ~1 minuut.
#   sh toets-taken.sh          nl, en en de
#   sh toets-taken.sh de       alleen Duits
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
xcrun --sdk iphonesimulator swiftc -O -parse-as-library -target arm64-apple-ios26.0-simulator \
  toets-taken.swift App/Taken.swift Gedeeld/Voorvraag.swift Gedeeld/Beweging.swift App/Plannen.swift Gedeeld/AgendaKiezer.swift Gedeeld/BronZin.swift Gedeeld/Herkomst.swift App/Vorm.swift Gedeeld/HerinnerGesprek.swift App/Bestaand.swift App/Proef.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Notitie.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Modelgrens.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/KaartTaal.swift Gedeeld/MeloGezicht.swift Gedeeld/Kennis.swift Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Beeld.swift Gedeeld/Rekenen.swift Gedeeld/Tekstgrootte.swift Gedeeld/Bronsteun.swift Gedeeld/Hulplijn.swift Gedeeld/Betalen.swift Gedeeld/Betaaldag.swift App/Ruimte.swift Gedeeld/Keurder.swift Gedeeld/Buitenschoon.swift Gedeeld/Geheimfilter.swift -o build/toets/toets-taken
fout=0
for t in ${@:-nl en de}; do
  echo; xcrun simctl spawn "${SIM:-booted}" "$(pwd)/build/toets/toets-taken" -AppleLanguages "($t)" || fout=1
done
exit $fout
