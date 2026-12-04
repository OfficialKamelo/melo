#!/bin/sh
# Oude nacontroles niet over antwoorden van Melo Cloud of je eigen AI (2 dec 2026, punt 1; toets-kluisnacontrole.swift):
# komt het antwoord via de kluishaak, dan wordt Gesprek.bijstellen niet toegepast. Aparte toetsschrijver (docs/testen/TOETS-EERST.md).
# Echt Gesprek met -D MELO_TOETS, nep-haak; geen model, simulator, scherm of netwerk. Zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -D MELO_TOETS -parse-as-library -target arm64-apple-macos26.0 toets-kluisnacontrole.swift Willekeur.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Modelgrens.swift Gedeeld/KaartTaal.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Beweging.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Kennis.swift Gedeeld/Rekenen.swift Gedeeld/Beeld.swift Gedeeld/Bronsteun.swift Gedeeld/Herkomst.swift Gedeeld/Notitie.swift Gedeeld/Hulplijn.swift -o build/toets/toets-kluisnacontrole
MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./build/toets/toets-kluisnacontrole -AppleLanguages "(${TAAL:-nl})"
