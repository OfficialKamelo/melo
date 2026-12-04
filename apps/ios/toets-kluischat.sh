#!/bin/sh
# De chat met Melo Cloud op de iPhone (2 dec 2026, toets-kluischat.swift): geen herschrijven door oude nacontroles, één kluisvraag
# per vraag, de waakhond laat een trage kluis met rust, het gesprek gaat als eerder mee. Aparte toetsschrijver
# (docs/testen/TOETS-EERST.md). Echt Gesprek met -D MELO_TOETS, nep-haak; geen model, simulator, scherm of netwerk.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -D MELO_TOETS -parse-as-library -target arm64-apple-macos26.0 toets-kluischat.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Modelgrens.swift Gedeeld/KaartTaal.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Beweging.swift Gedeeld/Stappen.swift Gedeeld/Talen.swift Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Kennis.swift Gedeeld/Rekenen.swift Gedeeld/Beeld.swift Gedeeld/Bronsteun.swift Gedeeld/Herkomst.swift Gedeeld/Notitie.swift Gedeeld/Hulplijn.swift -o build/toets/toets-kluischat
MELO_TALEN="$(pwd)/Talen" ./build/toets/toets-kluischat -AppleLanguages "(${TAAL:-nl})"
