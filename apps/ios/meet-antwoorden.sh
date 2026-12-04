#!/bin/sh
# Meet de antwoorden van Melo op deze Mac (model van Apple, zelfde regels als de app) in het Nederlands, Engels en Duits.
# Duurt een paar minuten. Uitkomst: meting/<moment>-<taal>.json en .md, met de verschillen met de vorige meting.
#   sh meet-antwoorden.sh          alle drie de talen
#   sh meet-antwoorden.sh de       alleen Duits
set -e
cd "$(dirname "$0")"
mkdir -p build/meet
swiftc -O -parse-as-library -target arm64-apple-macos26.0 meet-antwoorden.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Notitie.swift Gedeeld/Hulplijn.swift Gedeeld/Modelgrens.swift Gedeeld/Bronsteun.swift Gedeeld/Herkomst.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Beweging.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Kennis.swift Gedeeld/Rekenen.swift Gedeeld/Beeld.swift -o build/meet/meet
for t in ${@:-nl en de}; do
  echo; ./build/meet/meet -AppleLanguages "($t)"
done
