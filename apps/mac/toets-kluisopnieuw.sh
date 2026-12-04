#!/bin/sh
# Toets kluis opnieuw (30 nov 2026): KluisLijnTinfoil.moetOpnieuw en KluisBewijs.vers, met de echte bronbestanden.
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Geen netwerk, zonder venster.
# KluisLijnTinfoil.swift importeert de Tinfoil-SDK. Die bouwt swiftc niet zelf: we gebruiken de modules en .o-bestanden van de
# laatste Xcode-bouw in build-strakker/Build/Products/Debug (onnxruntime niet nodig; TinfoilGo vraagt -lresolv).
set -e
cd "$(dirname "$0")"
P=build-strakker/Build/Products/Debug
if [ ! -d "$P/Tinfoil.swiftmodule" ]; then
  echo "✗ kluisopnieuw: geen Tinfoil-module in $P (eerst één keer de app bouwen in Xcode)"; exit 2
fi
mkdir -p .toets
rm -f .toets/toets-kluisopnieuw
O=$(ls "$P"/*.o | grep -v -i onnx)
swiftc -O -parse-as-library -target arm64-apple-macos26.0 -I "$P" -F "$P" toets-kluisopnieuw.swift KluisLijnTinfoil.swift AltijdKluis.swift Antwoordvorm.swift Denkplek.swift DenkplekMelder.swift EigenServer.swift MeloStappen.swift Streepjes.swift Talen.swift $O -lc++ -lresolv -Xlinker -dead_strip -o .toets/toets-kluisopnieuw 2>&1 | grep -v -E "^ld: warning" >&2 || true
[ -x .toets/toets-kluisopnieuw ] || { echo "✗ kluisopnieuw: bouwen mislukt"; exit 1; }
MELO_ZONDER_VENSTER=1 ./.toets/toets-kluisopnieuw -AppleLanguages "(nl)"
