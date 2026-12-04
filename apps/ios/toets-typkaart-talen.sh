#!/bin/sh
# Toetst de typkaart in 15 talen (App/Vorm.swift, Herkenning.afspraken in Gedeeld/Talen.swift) en de briefkop in de taal van
# de vraag (Gedeeld/Betalen.swift, BronZin.swift), zonder model en zonder simulator (16 nov 2026). De afspraakzinnen A01-A08
# komen uit de taaltoets (harnas/toets20/talen, een kopie van melo-mac harnas/toets20/talen). Gebouwd als Mac Catalyst, zodat
# hij gewoon op deze Mac draait. Een paar talen: TALEN="fr ja" sh toets-typkaart-talen.sh
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
BRONNEN=$(grep -o "toets-vorm.swift .* -o build" toets-vorm.sh | sed 's/^toets-vorm.swift //; s/ -o build$//')
SDK=$(xcrun --sdk macosx --show-sdk-path)
xcrun swiftc -Onone -j 10 -parse-as-library -sdk "$SDK" -target arm64-apple-ios26.0-macabi \
  -Fsystem "$SDK/System/iOSSupport/System/Library/Frameworks" -I "$SDK/System/iOSSupport/usr/lib/swift" -L "$SDK/System/iOSSupport/usr/lib/swift" \
  toets-typkaart-talen.swift $BRONNEN -o build/toets/toets-typkaart-talen
MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./build/toets/toets-typkaart-talen -AppleLanguages "(${TAAL:-nl})"
