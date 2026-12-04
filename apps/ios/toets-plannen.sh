#!/bin/sh
# Toetst de tools agenda en plan (App/Plannen.swift) met de echte AI van Apple, in de iOS-simulator die nu aan staat
# (die gebruikt het model van deze Mac). Schrijft niets in een agenda. Per taal ~1 minuut.
#   sh toets-plannen.sh          nl, en en de
#   sh toets-plannen.sh de       alleen Duits
#   KAAL=1 sh toets-plannen.sh   zonder aanwijzing en nakijken (zoals vóór 22 okt), om het verschil te zien
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
xcrun --sdk iphonesimulator swiftc -O -parse-as-library -target arm64-apple-ios26.0-simulator \
  toets-plannen.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/Beweging.swift App/Plannen.swift Gedeeld/Voorvraag.swift Gedeeld/AgendaKiezer.swift Gedeeld/BronZin.swift Gedeeld/Herkomst.swift App/Vorm.swift Gedeeld/HerinnerGesprek.swift App/Bestaand.swift App/Proef.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Notitie.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Modelgrens.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/KaartTaal.swift Gedeeld/MeloGezicht.swift Gedeeld/Kennis.swift Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Beeld.swift Gedeeld/Rekenen.swift Gedeeld/Tekstgrootte.swift Gedeeld/Bronsteun.swift Gedeeld/Hulplijn.swift Gedeeld/Betalen.swift Gedeeld/Betaaldag.swift App/Ruimte.swift Gedeeld/Keurder.swift -o build/toets/toets-plannen
fout=0
for t in ${@:-nl en de}; do
  echo; xcrun simctl spawn ${SIM:-booted} "$(pwd)/build/toets/toets-plannen" -AppleLanguages "($t)" ${KAAL:+-kaal} || fout=1
done
exit $fout
