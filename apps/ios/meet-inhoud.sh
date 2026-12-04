#!/bin/sh
# Meet de inhoud van Melo's antwoorden op adviesvragen met de AI van Apple op deze Mac (zelfde model als de iPhone; vragen in
# KAMELO/tests/inhoud/vragen.json). Uitslag in inhoudtoets/uitslag.txt. Duurt een paar minuten.
#   sh meet-inhoud.sh [--zonder-kennis] [--keer N]
set -e
cd "$(dirname "$0")"
mkdir -p build/inhoudtoets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 inhoudtoets/meet.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Notitie.swift Gedeeld/Hulplijn.swift Gedeeld/Modelgrens.swift Gedeeld/Bronsteun.swift Gedeeld/Herkomst.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Beweging.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Rekenen.swift \
  Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Kennis.swift Gedeeld/Beeld.swift -o build/inhoudtoets/meet
./build/inhoudtoets/meet "$@"
